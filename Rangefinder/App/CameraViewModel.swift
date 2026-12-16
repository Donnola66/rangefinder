import AVFoundation
import CoreImage
import ImageIO
import Metal
import Photos
import SwiftUI
import UniformTypeIdentifiers

struct StripItem: Identifiable {
    let id: String
    let name: String
}

private struct ThumbJob {
    let id: String
    let stack: LookStack
}

final class CameraViewModel: ObservableObject {

    let camera = CameraManager()
    let renderer = PreviewRenderer()
    private let engine = LookEngine.shared

    // MARK: Stato UI

    @Published var category: LookCategory = .leica { didSet { thumbsDirty = true } }
    @Published var selection: [LookCategory: String] = [
        .leica: "leica.standard",
        .fuji: "fuji.cc",
        .polaroid: "polaroid.600",
        .film: "film.portra400"
    ]
    @Published var lensID = "aurelio" { didSet { thumbsDirty = true } }
    @Published var filmID = "crema" { didSet { thumbsDirty = true } }
    @Published var flashID = "off"
    @Published var hipstaTab: HipstaTab = .lens { didSet { thumbsDirty = true } }
    @Published var aspect: AspectRatio = .r4x3
    @Published var adjustments = Adjustments()
    @Published var thumbnails: [String: UIImage] = [:]
    @Published var lastPhoto: UIImage?
    @Published var savingCount = 0
    @Published var blink = false
    @Published var showGrid = false
    @Published var saveOriginal = false
    @Published var message: String?
    @Published var focusResetCounter = 0

    // MARK: Code e contesti

    private let processingQueue = DispatchQueue(label: "rangefinder.processing", qos: .userInitiated)
    private let thumbQueue = DispatchQueue(label: "rangefinder.thumbs", qos: .utility)
    private lazy var photoContext: CIContext = {
        let options: [CIContextOption: Any] = [
            .workingColorSpace: CGColorSpace(name: CGColorSpace.extendedLinearSRGB)!,
            .cacheIntermediates: false
        ]
        if let device = MTLCreateSystemDefaultDevice() {
            return CIContext(mtlDevice: device, options: options)
        }
        return CIContext(options: options)
    }()
    private let thumbContext = CIContext(options: [
        .workingColorSpace: CGColorSpace(name: CGColorSpace.extendedLinearSRGB)!,
        .cacheIntermediates: false
    ])
    private var lastThumbTime: CFTimeInterval = 0
    private var thumbBusy = false
    private var thumbsDirty = true

    init() {
        renderer.configProvider = { [weak self] in self?.renderConfig() }
        camera.onFrame = { [weak self] image, front in
            guard let self else { return }
            self.renderer.push(image, isFront: front)
            self.maybeRenderThumbnails(from: image)
        }
        camera.onWillCapture = { [weak self] in self?.shutterBlink() }
        camera.onSubjectAreaChange = { [weak self] in self?.focusResetCounter += 1 }
    }

    func start() { camera.start() }
    func stop() { camera.stop() }

    // MARK: Look corrente

    var currentStack: LookStack {
        if category == .hipsta {
            return HipstaKit.stack(lens: HipstaKit.lens(lensID),
                                   film: HipstaKit.film(filmID),
                                   flash: HipstaKit.flash(flashID))
        }
        return currentLook?.stack ?? LookCatalog.leica[0].stack
    }

    private var currentLook: Look? {
        let looks = LookCatalog.looks(for: category)
        let id = selection[category]
        return looks.first { $0.id == id } ?? looks.first
    }

    var currentTitle: String {
        if category == .hipsta {
            var parts = [HipstaKit.lens(lensID).name, HipstaKit.film(filmID).name]
            if flashID != "off" { parts.append(HipstaKit.flash(flashID).name) }
            return parts.joined(separator: " · ")
        }
        return "\(category.title.capitalized) \(currentLook?.name ?? "")"
    }

    var forcedAspect: AspectRatio? { currentStack.aspect }
    var effectiveAspect: AspectRatio { forcedAspect ?? aspect }

    func renderConfig() -> RenderConfig {
        let stack = currentStack
        return RenderConfig(stack: stack,
                            adjustments: adjustments,
                            aspect: aspect,
                            cube: engine.cube(for: stack, intensity: adjustments.intensity))
    }

    // MARK: Striscia dei look

    var stripKey: String { category.rawValue + hipstaTab.rawValue }

    var stripItems: [StripItem] {
        switch category {
        case .hipsta:
            switch hipstaTab {
            case .lens: return HipstaKit.lenses.map { StripItem(id: "L." + $0.id, name: $0.name) }
            case .film: return HipstaKit.films.map { StripItem(id: "F." + $0.id, name: $0.name) }
            case .flash: return HipstaKit.flashes.map { StripItem(id: "X." + $0.id, name: $0.name) }
            }
        default:
            return LookCatalog.looks(for: category).map { StripItem(id: $0.id, name: $0.name) }
        }
    }

    var selectedStripID: String {
        switch category {
        case .hipsta:
            switch hipstaTab {
            case .lens: return "L." + lensID
            case .film: return "F." + filmID
            case .flash: return "X." + flashID
            }
        default:
            return selection[category] ?? ""
        }
    }

    func select(_ id: String) {
        UISelectionFeedbackGenerator().selectionChanged()
        if category == .hipsta {
            let raw = String(id.dropFirst(2))
            switch hipstaTab {
            case .lens: lensID = raw
            case .film: filmID = raw
            case .flash: flashID = raw
            }
        } else {
            selection[category] = id
        }
    }

    func shiftCategory(_ delta: Int) {
        let all = LookCategory.allCases
        guard let i = all.firstIndex(of: category) else { return }
        let j = i + delta
        guard all.indices.contains(j) else { return }
        UISelectionFeedbackGenerator().selectionChanged()
        category = all[j]
    }

    func cycleAspect() {
        guard forcedAspect == nil else { return }
        aspect = aspect.next
    }

    func cycleFlash() {
        switch camera.flashMode {
        case .off: camera.flashMode = .auto
        case .auto: camera.flashMode = .on
        default: camera.flashMode = .off
        }
    }

    // MARK: Miniature live (ogni ~1,5 s, in background)

    private func maybeRenderThumbnails(from image: CIImage) {
        let now = CACurrentMediaTime()
        let interval: CFTimeInterval = thumbsDirty ? 0.15 : 1.5
        guard now - lastThumbTime > interval, !thumbBusy else { return }
        lastThumbTime = now
        thumbBusy = true
        thumbsDirty = false

        let ext = image.extent
        let s = 200 / min(ext.width, ext.height)
        let small = image.transformed(by: CGAffineTransform(scaleX: s, y: s))

        DispatchQueue.main.async {
            let jobs = self.thumbnailJobs()
            self.thumbQueue.async {
                defer { self.thumbBusy = false }
                guard let cg = self.thumbContext.createCGImage(small, from: small.extent) else { return }
                let base = CIImage(cgImage: cg)
                var out: [String: UIImage] = [:]
                for job in jobs {
                    let cube = self.engine.cube(for: job.stack, intensity: 1)
                    let r = self.engine.process(base, stack: job.stack, adjustments: .thumbnail,
                                                aspect: .r1x1, cube: cube, seed: 1, aspectOverride: .r1x1)
                    if let img = self.thumbContext.createCGImage(r.image, from: r.image.extent) {
                        out[job.id] = UIImage(cgImage: img)
                    }
                }
                DispatchQueue.main.async {
                    self.thumbnails.merge(out) { _, new in new }
                }
            }
        }
    }

    private func thumbnailJobs() -> [ThumbJob] {
        switch category {
        case .hipsta:
            let lens = HipstaKit.lens(lensID)
            let film = HipstaKit.film(filmID)
            let noFilm = HipstaKit.film("nessuna")
            let noFlash = HipstaKit.flash("off")
            let neutral = HipstaKit.lens("neutro")
            switch hipstaTab {
            case .lens:
                return HipstaKit.lenses.map { ThumbJob(id: "L." + $0.id, stack: HipstaKit.stack(lens: $0, film: noFilm, flash: noFlash)) }
            case .film:
                return HipstaKit.films.map { ThumbJob(id: "F." + $0.id, stack: HipstaKit.stack(lens: neutral, film: $0, flash: noFlash)) }
            case .flash:
                return HipstaKit.flashes.map { ThumbJob(id: "X." + $0.id, stack: HipstaKit.stack(lens: lens, film: film, flash: $0)) }
            }
        default:
            return LookCatalog.looks(for: category).map { ThumbJob(id: $0.id, stack: $0.stack) }
        }
    }

    // MARK: Scatto

    func capture() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        let config = renderConfig()
        let keepOriginal = saveOriginal
        savingCount += 1
        camera.capturePhoto { [weak self] data in
            guard let self else { return }
            guard let data else {
                DispatchQueue.main.async {
                    self.savingCount -= 1
                    self.show("Scatto non riuscito")
                }
                return
            }
            self.processingQueue.async {
                self.develop(data, config: config, keepOriginal: keepOriginal)
            }
        }
    }

    /// "Sviluppo": applica il look alla foto a piena risoluzione e la salva in HEIC (Display P3).
    private func develop(_ data: Data, config: RenderConfig, keepOriginal: Bool) {
        defer { DispatchQueue.main.async { self.savingCount -= 1 } }
        guard let source = CIImage(data: data, options: [.applyOrientationProperty: true]) else {
            DispatchQueue.main.async { self.show("Impossibile leggere la foto") }
            return
        }

        let result = engine.process(source,
                                    stack: config.stack,
                                    adjustments: config.adjustments,
                                    aspect: config.aspect,
                                    cube: config.cube,
                                    seed: CGFloat.random(in: 0...1000))
        var image = result.image
        image = image.transformed(by: CGAffineTransform(translationX: -image.extent.minX, y: -image.extent.minY))

        // Metadati EXIF originali, con orientamento già applicato
        var props = source.properties
        props[kCGImagePropertyOrientation as String] = 1
        if var tiff = props[kCGImagePropertyTIFFDictionary as String] as? [String: Any] {
            tiff[kCGImagePropertyTIFFOrientation as String] = 1
            props[kCGImagePropertyTIFFDictionary as String] = tiff
        }
        if var exif = props[kCGImagePropertyExifDictionary as String] as? [String: Any] {
            exif.removeValue(forKey: kCGImagePropertyExifPixelXDimension as String)
            exif.removeValue(forKey: kCGImagePropertyExifPixelYDimension as String)
            props[kCGImagePropertyExifDictionary as String] = exif
        }
        props.removeValue(forKey: kCGImagePropertyPixelWidth as String)
        props.removeValue(forKey: kCGImagePropertyPixelHeight as String)
        image = image.settingProperties(props)

        let p3 = CGColorSpace(name: CGColorSpace.displayP3)!
        let quality = CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String)
        guard let heic = photoContext.heifRepresentation(of: image, format: .RGBA8, colorSpace: p3,
                                                         options: [quality: 0.92]) else {
            DispatchQueue.main.async { self.show("Errore nello sviluppo della foto") }
            return
        }

        let ts = 240 / max(image.extent.width, image.extent.height)
        let small = image.transformed(by: CGAffineTransform(scaleX: ts, y: ts))
        let thumb = photoContext.createCGImage(small, from: small.extent).map { UIImage(cgImage: $0) }
        DispatchQueue.main.async {
            if let thumb { self.lastPhoto = thumb }
        }

        save(heic, original: keepOriginal ? data : nil)
    }

    private func save(_ heic: Data, original: Data?) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { self.show("Consenti l'aggiunta a Foto nelle Impostazioni") }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                let request = PHAssetCreationRequest.forAsset()
                let options = PHAssetResourceCreationOptions()
                options.uniformTypeIdentifier = UTType.heic.identifier
                request.addResource(with: .photo, data: heic, options: options)
                if let original {
                    let raw = PHAssetCreationRequest.forAsset()
                    raw.addResource(with: .photo, data: original, options: nil)
                }
            }) { ok, _ in
                if !ok { DispatchQueue.main.async { self.show("Salvataggio in Foto non riuscito") } }
            }
        }
    }

    private func shutterBlink() {
        blink = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            withAnimation(.easeOut(duration: 0.2)) { self.blink = false }
        }
    }

    func show(_ text: String) {
        withAnimation { message = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            withAnimation { if self.message == text { self.message = nil } }
        }
    }
}
