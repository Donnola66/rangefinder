import AVFoundation
import CoreImage
import CoreMotion
import UIKit

struct ZoomPreset: Identifiable, Equatable {
    var id: CGFloat { display }
    let display: CGFloat     // valore mostrato (0.5, 1, 2, 3, 5)
    let factor: CGFloat      // videoZoomFactor reale del dispositivo
}

struct ResolutionOption: Identifiable, Equatable {
    let id: Int
    let width: Int32
    let height: Int32
    var megapixels: Int { Int((Double(width) * Double(height) / 1_000_000).rounded()) }
    var label: String { "\(megapixels) MP" }
}

/// Gestione AVFoundation: sessione, obiettivi, zoom, messa a fuoco, scatto.
final class CameraManager: NSObject, ObservableObject {

    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "rangefinder.session")
    private let videoQueue = DispatchQueue(label: "rangefinder.video", qos: .userInteractive)
    private let videoOutput = AVCaptureVideoDataOutput()
    private let photoOutput = AVCapturePhotoOutput()
    private var input: AVCaptureDeviceInput?
    private var inProgress: [Int64: PhotoDelegate] = [:]
    private var isConfigured = false
    private var subjectObserver: NSObjectProtocol?
    private let motion = CMMotionManager()
    private var maxDimensions: [CMVideoDimensions] = []

    /// Letto dal thread video per orientare i fotogrammi
    private(set) var isFront = false
    /// Fattore di zoom del dispositivo che corrisponde a "1×"
    private(set) var zoomBase: CGFloat = 1

    @Published private(set) var zoomPresets: [ZoomPreset] = []
    @Published private(set) var displayZoom: CGFloat = 1
    @Published var flashMode: AVCaptureDevice.FlashMode = .off
    @Published private(set) var orientation: UIDeviceOrientation = .portrait
    @Published private(set) var resolutions: [ResolutionOption] = []
    @Published private(set) var resolutionIndex: Int = 0
    @Published private(set) var authorizationDenied = false
    @Published private(set) var isFrontPublished = false

    /// Chiamato sul thread video con il fotogramma già orientato in verticale
    var onFrame: ((CIImage, Bool) -> Void)?
    var onWillCapture: (() -> Void)?
    var onSubjectAreaChange: (() -> Void)?

    private var device: AVCaptureDevice? { input?.device }

    // MARK: - Avvio / arresto

    func start() {
        checkAuthorization { [weak self] granted in
            guard let self else { return }
            guard granted else {
                DispatchQueue.main.async { self.authorizationDenied = true }
                return
            }
            self.sessionQueue.async {
                if !self.isConfigured { self.configureSession() }
                if !self.session.isRunning { self.session.startRunning() }
            }
        }
        startMotion()
    }

    func stop() {
        sessionQueue.async {
            if self.session.isRunning { self.session.stopRunning() }
        }
        motion.stopAccelerometerUpdates()
    }

    private func checkAuthorization(_ completion: @escaping (Bool) -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: completion(true)
        case .notDetermined: AVCaptureDevice.requestAccess(for: .video, completionHandler: completion)
        default: completion(false)
        }
    }

    // MARK: - Configurazione

    private func configureSession() {
        session.beginConfiguration()
        session.sessionPreset = .photo

        guard let dev = Self.bestDevice(for: .back),
              let inp = try? AVCaptureDeviceInput(device: dev),
              session.canAddInput(inp) else {
            session.commitConfiguration()
            return
        }
        session.addInput(inp)
        input = inp

        videoOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(self, queue: videoQueue)
        if session.canAddOutput(videoOutput) { session.addOutput(videoOutput) }

        if session.canAddOutput(photoOutput) { session.addOutput(photoOutput) }
        photoOutput.maxPhotoQualityPrioritization = .quality

        session.commitConfiguration()
        isConfigured = true
        deviceDidChange(dev)
    }

    static func bestDevice(for position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        let types: [AVCaptureDevice.DeviceType] = position == .back
            ? [.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera]
            : [.builtInTrueDepthCamera, .builtInWideAngleCamera]
        for type in types {
            if let d = AVCaptureDevice.default(type, for: .video, position: position) { return d }
        }
        return nil
    }

    /// Da chiamare sulla sessionQueue dopo ogni cambio di obiettivo/fotocamera
    private func deviceDidChange(_ dev: AVCaptureDevice) {
        isFront = dev.position == .front

        if let conn = videoOutput.connection(with: .video) {
            if conn.isVideoMirroringSupported {
                conn.automaticallyAdjustsVideoMirroring = false
                conn.isVideoMirrored = false
            }
            if conn.isVideoRotationAngleSupported(0) { conn.videoRotationAngle = 0 }
        }

        // Zoom: con una fotocamera virtuale il fattore 1.0 è l'ultra-grandangolo (0,5×)
        let hasUltraWide = dev.constituentDevices.contains { $0.deviceType == .builtInUltraWideCamera }
        let switches = dev.virtualDeviceSwitchOverVideoZoomFactors.map { CGFloat(truncating: $0) }
        let base: CGFloat = hasUltraWide ? (switches.first ?? 1) : 1
        zoomBase = base
        let maxFactor = min(dev.maxAvailableVideoZoomFactor, base * 25)

        var presets: [ZoomPreset] = []
        if hasUltraWide { presets.append(ZoomPreset(display: 1 / base, factor: 1)) }
        presets.append(ZoomPreset(display: 1, factor: base))
        if dev.position == .back {
            var tele: CGFloat?
            if hasUltraWide, switches.count > 1 {
                tele = switches[1] / base
            } else if !hasUltraWide, dev.deviceType == .builtInDualCamera, let s = switches.first {
                tele = s
            }
            if 2 * base <= maxFactor, tele == nil || abs((tele ?? 0) - 2) > 0.2 {
                presets.append(ZoomPreset(display: 2, factor: 2 * base))
            }
            if let t = tele, t * base <= maxFactor {
                presets.append(ZoomPreset(display: t, factor: t * base))
            }
        }
        presets.sort { $0.display < $1.display }

        do {
            try dev.lockForConfiguration()
            dev.videoZoomFactor = base
            if dev.isFocusModeSupported(.continuousAutoFocus) { dev.focusMode = .continuousAutoFocus }
            if dev.isExposureModeSupported(.continuousAutoExposure) { dev.exposureMode = .continuousAutoExposure }
            dev.isSubjectAreaChangeMonitoringEnabled = true
            dev.unlockForConfiguration()
        } catch {}

        // Risoluzioni disponibili (12 / 24 / 48 MP a seconda del modello)
        let dims = dev.activeFormat.supportedMaxPhotoDimensions
            .sorted { Int($0.width) * Int($0.height) < Int($1.width) * Int($1.height) }
        maxDimensions = dims
        let options = dims.enumerated().map { ResolutionOption(id: $0.offset, width: $0.element.width, height: $0.element.height) }
        var chosen = 0
        for (i, d) in dims.enumerated() where Int(d.width) * Int(d.height) <= 25_000_000 { chosen = i }
        applyResolution(chosen)

        if let obs = subjectObserver { NotificationCenter.default.removeObserver(obs) }
        subjectObserver = NotificationCenter.default.addObserver(forName: .AVCaptureDeviceSubjectAreaDidChange,
                                                                 object: dev, queue: .main) { [weak self] _ in
            self?.resetFocus()
            self?.onSubjectAreaChange?()
        }

        let front = isFront
        DispatchQueue.main.async {
            self.zoomPresets = presets
            self.displayZoom = 1
            self.resolutions = options
            self.resolutionIndex = chosen
            self.isFrontPublished = front
        }
    }

    private func applyResolution(_ index: Int) {
        guard maxDimensions.indices.contains(index) else { return }
        photoOutput.maxPhotoDimensions = maxDimensions[index]
    }

    func setResolution(_ index: Int) {
        resolutionIndex = index
        sessionQueue.async { self.applyResolution(index) }
    }

    // MARK: - Fotocamera frontale / posteriore

    func switchCamera() {
        sessionQueue.async {
            let newPosition: AVCaptureDevice.Position = self.isFront ? .back : .front
            guard let dev = Self.bestDevice(for: newPosition),
                  let newInput = try? AVCaptureDeviceInput(device: dev) else { return }
            self.session.beginConfiguration()
            if let old = self.input { self.session.removeInput(old) }
            if self.session.canAddInput(newInput) {
                self.session.addInput(newInput)
                self.input = newInput
            } else if let old = self.input {
                self.session.addInput(old)
            }
            self.session.commitConfiguration()
            if let current = self.device { self.deviceDidChange(current) }
        }
    }

    // MARK: - Zoom

    var currentFactor: CGFloat { displayZoom * zoomBase }

    func setZoom(factor: CGFloat, animated: Bool) {
        sessionQueue.async {
            guard let dev = self.device else { return }
            let upper = min(dev.maxAvailableVideoZoomFactor, self.zoomBase * 25)
            let f = max(dev.minAvailableVideoZoomFactor, min(factor, upper))
            do {
                try dev.lockForConfiguration()
                if animated {
                    dev.ramp(toVideoZoomFactor: f, withRate: 12)
                } else {
                    dev.cancelVideoZoomRamp()
                    dev.videoZoomFactor = f
                }
                dev.unlockForConfiguration()
            } catch {}
            let display = f / self.zoomBase
            DispatchQueue.main.async { self.displayZoom = display }
        }
    }

    // MARK: - Fuoco ed esposizione

    /// `point` in coordinate dispositivo (0...1, orizzontale, origine in alto a sinistra)
    func focus(at point: CGPoint) {
        sessionQueue.async {
            guard let dev = self.device else { return }
            do {
                try dev.lockForConfiguration()
                if dev.isFocusPointOfInterestSupported, dev.isFocusModeSupported(.autoFocus) {
                    dev.focusPointOfInterest = point
                    dev.focusMode = .autoFocus
                }
                if dev.isExposurePointOfInterestSupported, dev.isExposureModeSupported(.autoExpose) {
                    dev.exposurePointOfInterest = point
                    dev.exposureMode = .autoExpose
                }
                dev.setExposureTargetBias(0, completionHandler: nil)
                dev.isSubjectAreaChangeMonitoringEnabled = true
                dev.unlockForConfiguration()
            } catch {}
        }
    }

    func resetFocus() {
        sessionQueue.async {
            guard let dev = self.device else { return }
            do {
                try dev.lockForConfiguration()
                let center = CGPoint(x: 0.5, y: 0.5)
                if dev.isFocusPointOfInterestSupported { dev.focusPointOfInterest = center }
                if dev.isFocusModeSupported(.continuousAutoFocus) { dev.focusMode = .continuousAutoFocus }
                if dev.isExposurePointOfInterestSupported { dev.exposurePointOfInterest = center }
                if dev.isExposureModeSupported(.continuousAutoExposure) { dev.exposureMode = .continuousAutoExposure }
                dev.setExposureTargetBias(0, completionHandler: nil)
                dev.unlockForConfiguration()
            } catch {}
        }
    }

    func setExposureBias(_ bias: Float) {
        sessionQueue.async {
            guard let dev = self.device else { return }
            let b = max(dev.minExposureTargetBias, min(bias, dev.maxExposureTargetBias))
            do {
                try dev.lockForConfiguration()
                dev.setExposureTargetBias(b, completionHandler: nil)
                dev.unlockForConfiguration()
            } catch {}
        }
    }

    // MARK: - Orientamento (accelerometro: funziona anche col blocco rotazione)

    private func startMotion() {
        guard motion.isAccelerometerAvailable, !motion.isAccelerometerActive else { return }
        motion.accelerometerUpdateInterval = 0.2
        motion.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let self, let a = data?.acceleration else { return }
            var o = self.orientation
            if abs(a.y) > abs(a.x) + 0.2 {
                o = a.y < 0 ? .portrait : .portraitUpsideDown
            } else if abs(a.x) > abs(a.y) + 0.2 {
                o = a.x < 0 ? .landscapeLeft : .landscapeRight
            }
            if o != self.orientation { self.orientation = o }
        }
    }

    private var captureRotationAngle: CGFloat {
        switch orientation {
        case .landscapeLeft: return 0
        case .landscapeRight: return 180
        case .portraitUpsideDown: return 270
        default: return 90
        }
    }

    // MARK: - Scatto

    /// Restituisce (su un thread in background) i dati HEIC/JPEG originali dello scatto.
    func capturePhoto(completion: @escaping (Data?) -> Void) {
        let angle = captureRotationAngle
        let flash = flashMode
        sessionQueue.async {
            let settings: AVCapturePhotoSettings
            if self.photoOutput.availablePhotoCodecTypes.contains(.hevc) {
                settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
            } else {
                settings = AVCapturePhotoSettings()
            }
            settings.maxPhotoDimensions = self.photoOutput.maxPhotoDimensions
            settings.photoQualityPrioritization = .quality
            if self.photoOutput.supportedFlashModes.contains(flash) { settings.flashMode = flash }

            if let conn = self.photoOutput.connection(with: .video) {
                if conn.isVideoRotationAngleSupported(angle) { conn.videoRotationAngle = angle }
                if conn.isVideoMirroringSupported {
                    conn.automaticallyAdjustsVideoMirroring = false
                    conn.isVideoMirrored = self.isFront
                }
            }

            let id = settings.uniqueID
            let delegate = PhotoDelegate(
                willCapture: { [weak self] in
                    DispatchQueue.main.async { self?.onWillCapture?() }
                },
                completion: { [weak self] data in
                    completion(data)
                    self?.sessionQueue.async { self?.inProgress[id] = nil }
                })
            self.inProgress[id] = delegate
            self.photoOutput.capturePhoto(with: settings, delegate: delegate)
        }
    }
}

// MARK: - Fotogrammi live

extension CameraManager: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let front = isFront
        let image = CIImage(cvPixelBuffer: pixelBuffer).oriented(front ? .leftMirrored : .right)
        onFrame?(image, front)
    }
}

// MARK: - Delegate di scatto

final class PhotoDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    private let willCapture: () -> Void
    private let completion: (Data?) -> Void
    private var data: Data?

    init(willCapture: @escaping () -> Void, completion: @escaping (Data?) -> Void) {
        self.willCapture = willCapture
        self.completion = completion
    }

    func photoOutput(_ output: AVCapturePhotoOutput, willCapturePhotoFor resolvedSettings: AVCaptureResolvedPhotoSettings) {
        willCapture()
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if error == nil { data = photo.fileDataRepresentation() }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
        completion(data)
    }
}
