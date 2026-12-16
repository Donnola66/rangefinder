import CoreImage
import MetalKit
import SwiftUI

struct RenderConfig {
    var stack: LookStack
    var adjustments: Adjustments
    var aspect: AspectRatio
    var cube: Data?
}

/// Geometria dell'ultimo fotogramma disegnato: serve a convertire un tocco in un punto di messa a fuoco.
struct PreviewLayout {
    var viewSize: CGSize
    var drawableSize: CGSize
    var origin: CGPoint
    var fit: CGFloat
    var contentRect: CGRect
    var cropRect: CGRect
    var inputSize: CGSize
    var isFront: Bool
}

/// Disegna il mirino con Metal: ogni fotogramma passa per la stessa pipeline dello scatto.
final class PreviewRenderer: NSObject, MTKViewDelegate {

    private let device: MTLDevice?
    private let commandQueue: MTLCommandQueue?
    private let context: CIContext
    private let engine = LookEngine.shared
    private let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

    private let lock = NSLock()
    private var latest: CIImage?
    private var latestIsFront = false

    var configProvider: (() -> RenderConfig?)?
    private(set) var layout: PreviewLayout?

    override init() {
        device = MTLCreateSystemDefaultDevice()
        commandQueue = device?.makeCommandQueue()
        let options: [CIContextOption: Any] = [
            .workingColorSpace: CGColorSpace(name: CGColorSpace.extendedLinearSRGB)!,
            .cacheIntermediates: false
        ]
        if let device {
            context = CIContext(mtlDevice: device, options: options)
        } else {
            context = CIContext(options: options)
        }
        super.init()
    }

    /// Chiamato dal thread video
    func push(_ frame: CIImage, isFront: Bool) {
        lock.lock()
        latest = frame
        latestIsFront = isFront
        lock.unlock()
    }

    func makeView() -> MTKView {
        let view = MTKView(frame: .zero, device: device)
        view.delegate = self
        view.framebufferOnly = false
        view.colorPixelFormat = .bgra8Unorm
        view.preferredFramesPerSecond = 30
        view.enableSetNeedsDisplay = false
        view.isPaused = false
        view.autoResizeDrawable = true
        view.backgroundColor = .black
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        return view
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        lock.lock()
        let frame = latest
        let front = latestIsFront
        lock.unlock()

        let ds = view.drawableSize
        guard let frame,
              ds.width > 0, ds.height > 0,
              let config = configProvider?(),
              let drawable = view.currentDrawable,
              let buffer = commandQueue?.makeCommandBuffer() else { return }

        // Porta il fotogramma alla risoluzione dello schermo prima degli effetti:
        // tutti i parametri sono relativi al lato corto, quindi la resa è identica allo scatto.
        let fe = frame.extent
        let pre = min(ds.width / fe.width, ds.height / fe.height)
        let input = frame.transformed(by: CGAffineTransform(translationX: -fe.minX, y: -fe.minY)
            .concatenating(CGAffineTransform(scaleX: pre, y: pre)))

        let result = engine.process(input,
                                    stack: config.stack,
                                    adjustments: config.adjustments,
                                    aspect: config.aspect,
                                    cube: config.cube,
                                    seed: CGFloat.random(in: 0...1000))

        var out = result.image
        let oe = out.extent
        let fit = min(ds.width / oe.width, ds.height / oe.height)
        let ox = ((ds.width - oe.width * fit) / 2).rounded()
        let oy = ((ds.height - oe.height * fit) / 2).rounded()
        out = out.transformed(by: CGAffineTransform(translationX: -oe.minX, y: -oe.minY)
            .concatenating(CGAffineTransform(scaleX: fit, y: fit))
            .concatenating(CGAffineTransform(translationX: ox, y: oy)))

        let canvas = CGRect(origin: .zero, size: ds)
        out = out.composited(over: CIImage(color: CIColor(red: 0, green: 0, blue: 0)).cropped(to: canvas))

        context.render(out, to: drawable.texture, commandBuffer: buffer, bounds: canvas, colorSpace: srgb)
        buffer.present(drawable)
        buffer.commit()

        layout = PreviewLayout(viewSize: view.bounds.size,
                               drawableSize: ds,
                               origin: CGPoint(x: ox, y: oy),
                               fit: fit,
                               contentRect: result.contentRect,
                               cropRect: result.cropRect,
                               inputSize: input.extent.size,
                               isFront: front)
    }

    /// Punto toccato (coordinate della vista) -> punto di interesse del sensore. nil se fuori dalla foto.
    func devicePoint(for p: CGPoint) -> CGPoint? {
        guard let l = layout, l.viewSize.width > 0, l.fit > 0,
              l.contentRect.width > 0, l.contentRect.height > 0 else { return nil }
        let s = l.drawableSize.width / l.viewSize.width
        let px = p.x * s
        let pyCI = l.drawableSize.height - p.y * s
        let qx = (px - l.origin.x) / l.fit
        let qy = (pyCI - l.origin.y) / l.fit
        let ux = (qx - l.contentRect.minX) / l.contentRect.width
        let uy = (qy - l.contentRect.minY) / l.contentRect.height
        guard (0...1).contains(ux), (0...1).contains(uy) else { return nil }
        let fx = (l.cropRect.minX + ux * l.cropRect.width) / l.inputSize.width
        let fyTop = 1 - (l.cropRect.minY + uy * l.cropRect.height) / l.inputSize.height
        return l.isFront ? CGPoint(x: fyTop, y: fx) : CGPoint(x: fyTop, y: 1 - fx)
    }
}

struct CameraPreview: UIViewRepresentable {
    let renderer: PreviewRenderer

    func makeUIView(context: Context) -> MTKView {
        renderer.makeView()
    }

    func updateUIView(_ uiView: MTKView, context: Context) {}
}
