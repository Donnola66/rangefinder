import CoreImage
import Foundation
import simd

struct ProcessResult {
    let image: CIImage
    /// Area della foto all'interno dell'immagine finale (esclusa la cornice)
    let contentRect: CGRect
    /// Porzione dell'immagine di ingresso usata (ritaglio formato)
    let cropRect: CGRect
}

/// Motore unico: la stessa pipeline serve l'anteprima live e lo scatto a piena risoluzione,
/// così quello che vedi nel mirino è quello che salvi.
final class LookEngine {
    static let shared = LookEngine()

    private let lock = NSLock()
    private var cubes: [String: Data] = [:]
    private let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

    // MARK: - LUT

    func cube(for stack: LookStack, intensity: Double) -> Data? {
        guard !stack.colors.isEmpty else { return nil }
        let q = (intensity * 20).rounded() / 20
        let key = "\(stack.id)|\(q)"
        lock.lock()
        if let d = cubes[key] {
            lock.unlock()
            return d
        }
        lock.unlock()
        let data = LUTBuilder.cube(recipes: stack.colors, intensity: Float(q))
        lock.lock()
        if cubes.count > 120 { cubes.removeAll() }
        cubes[key] = data
        lock.unlock()
        return data
    }

    // MARK: - Pipeline

    func process(_ input: CIImage,
                 stack: LookStack,
                 adjustments: Adjustments,
                 aspect: AspectRatio,
                 cube: Data?,
                 seed: CGFloat,
                 aspectOverride: AspectRatio? = nil) -> ProcessResult {

        // Origine a zero
        var img = input.transformed(by: CGAffineTransform(translationX: -input.extent.minX, y: -input.extent.minY))
        let full = img.extent

        // 1) Formato
        let ratio = (aspectOverride ?? stack.aspect ?? aspect).longOverShort
        let crop = Self.cropRect(full, ratio: ratio)
        img = img.cropped(to: crop).transformed(by: CGAffineTransform(translationX: -crop.minX, y: -crop.minY))
        let ext = CGRect(origin: .zero, size: crop.size)
        img = img.cropped(to: ext)

        let w = ext.width
        let h = ext.height
        let short = min(w, h)
        let long = max(w, h)
        let center = CIVector(x: w / 2, y: h / 2)
        let o = stack.optics
        let t = stack.texture

        // 2) Colore (LUT 3D)
        if let cube {
            img = img.applyingFilter("CIColorCubeWithColorSpace", parameters: [
                "inputCubeDimension": LUTBuilder.dimension,
                "inputCubeData": cube,
                "inputColorSpace": srgb
            ])
        }

        // 3) Micro-contrasto
        if o.clarity > 0 {
            img = img.clampedToExtent()
                .applyingFilter("CIUnsharpMask", parameters: [
                    kCIInputRadiusKey: min(short * 0.012, 120),
                    kCIInputIntensityKey: CGFloat(o.clarity) * 0.5
                ])
                .cropped(to: ext)
        }

        // 4) Aberrazione cromatica
        if o.chromatic > 0 {
            img = Self.chromatic(img, amount: CGFloat(o.chromatic), ext: ext)
        }

        // 5) Sfocatura ai bordi (obiettivi giocattolo / istantanee)
        if o.edgeBlur > 0 {
            let mask = Self.radial(center, r0: short * 0.28, r1: long * 0.62,
                                   c0: CIColor(red: 0, green: 0, blue: 0),
                                   c1: CIColor(red: 1, green: 1, blue: 1)).cropped(to: ext)
            img = img.clampedToExtent()
                .applyingFilter("CIMaskedVariableBlur", parameters: [
                    "inputMask": mask,
                    kCIInputRadiusKey: short * 0.012 * CGFloat(o.edgeBlur)
                ])
                .cropped(to: ext)
        }

        // 6) Bloom
        if o.bloom > 0 {
            img = img.clampedToExtent()
                .applyingFilter("CIBloom", parameters: [
                    kCIInputRadiusKey: short * 0.025,
                    kCIInputIntensityKey: CGFloat(o.bloom)
                ])
                .cropped(to: ext)
        }

        // 7) Halation (alone rosso attorno alle luci forti)
        if o.halation > 0 {
            img = Self.halation(img, amount: CGFloat(o.halation), ext: ext, short: short)
        }

        // 8) Vignettatura
        let v = CGFloat(o.vignette) * CGFloat(adjustments.vignette)
        if v > 0.001 {
            let edge = max(0, 1 - v)
            let diag = sqrt(w * w + h * h) / 2
            let grad = Self.radial(center,
                                   r0: diag * 0.45 * CGFloat(o.vignetteRadius),
                                   r1: diag * 1.05,
                                   c0: CIColor(red: 1, green: 1, blue: 1),
                                   c1: CIColor(red: edge, green: edge, blue: edge)).cropped(to: ext)
            img = grad.applyingFilter("CIMultiplyCompositing", parameters: [kCIInputBackgroundImageKey: img]).cropped(to: ext)
        }

        // 9) Flash colorato
        if let f = stack.flash, f.strength > 0 {
            let s = CGFloat(f.strength)
            let col = CIColor(red: CGFloat(f.color.x) * s, green: CGFloat(f.color.y) * s, blue: CGFloat(f.color.z) * s)
            let g = Self.radial(CIVector(x: w / 2, y: h * 0.55), r0: 0, r1: long * 0.75,
                                c0: col, c1: CIColor(red: 0, green: 0, blue: 0)).cropped(to: ext)
            img = g.applyingFilter("CIScreenBlendMode", parameters: [kCIInputBackgroundImageKey: img]).cropped(to: ext)
        }

        // 10) Fuga di luce
        if let leak = t.lightLeak, leak.strength > 0 {
            img = Self.lightLeak(img, leak: leak, ext: ext)
        }

        // 11) Grana
        let grain = CGFloat(t.grain) * CGFloat(adjustments.grain)
        if grain > 0.001 {
            img = Self.grain(img, amount: grain, size: CGFloat(t.grainSize), chroma: CGFloat(t.grainColor),
                             ext: ext, short: short, seed: seed)
        }

        // 12) Polvere
        if t.dust > 0 && adjustments.grain > 0 {
            img = Self.dust(img, amount: CGFloat(t.dust), ext: ext, short: short, seed: seed)
        }

        // 13) Cornice
        let framed = FrameRenderer.apply(img, style: stack.frame)
        return ProcessResult(image: framed.image, contentRect: framed.content, cropRect: crop)
    }

    // MARK: - Helper

    static func cropRect(_ ext: CGRect, ratio: CGFloat) -> CGRect {
        let w = ext.width
        let h = ext.height
        var cw = w
        var ch = h
        if w >= h {
            if w / h > ratio { cw = h * ratio } else { ch = w / ratio }
        } else {
            if h / w > ratio { ch = w * ratio } else { cw = h / ratio }
        }
        cw = cw.rounded(.down)
        ch = ch.rounded(.down)
        return CGRect(x: ((w - cw) / 2).rounded(.down) + ext.minX,
                      y: ((h - ch) / 2).rounded(.down) + ext.minY,
                      width: cw, height: ch)
    }

    static func radial(_ center: CIVector, r0: CGFloat, r1: CGFloat, c0: CIColor, c1: CIColor) -> CIImage {
        let f = CIFilter(name: "CIRadialGradient", parameters: [
            "inputCenter": center,
            "inputRadius0": r0,
            "inputRadius1": r1,
            "inputColor0": c0,
            "inputColor1": c1
        ])
        return f?.outputImage ?? CIImage.empty()
    }

    /// Rumore uniforme R,G,B indipendenti, alfa = 1, infinito (tile 1024 px).
    /// Generato una volta sola: a differenza di CIRandomGenerator ha alfa opaco,
    /// quindi i filtri colore non lo deformano.
    private static let noiseTile: CIImage = {
        let side = 1024
        var bytes = [UInt8](repeating: 255, count: side * side * 4)
        var state: UInt64 = 0x9E3779B97F4A7C15
        var i = 0
        while i < bytes.count {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            bytes[i] = UInt8(truncatingIfNeeded: state)
            bytes[i + 1] = UInt8(truncatingIfNeeded: state >> 8)
            bytes[i + 2] = UInt8(truncatingIfNeeded: state >> 16)
            i += 4
        }
        let data = Data(bytes)
        let tile = CIImage(bitmapData: data, bytesPerRow: side * 4,
                           size: CGSize(width: side, height: side),
                           format: .RGBA8, colorSpace: nil)
        return tile.applyingFilter("CIAffineTile", parameters: [
            kCIInputTransformKey: NSValue(cgAffineTransform: .identity)
        ])
    }()

    static func noise(seed: CGFloat) -> CIImage {
        let s = Int(abs(seed) * 7919) % 1024
        let ox = CGFloat(s)
        let oy = CGFloat((s * 37 + 101) % 1024)
        return noiseTile.transformed(by: CGAffineTransform(translationX: ox, y: oy))
    }

    private static func chromatic(_ img: CIImage, amount: CGFloat, ext: CGRect) -> CIImage {
        let w = ext.width
        let h = ext.height
        func scaled(_ s: CGFloat) -> CGAffineTransform {
            CGAffineTransform(translationX: w / 2, y: h / 2).scaledBy(x: s, y: s).translatedBy(x: -w / 2, y: -h / 2)
        }
        let base = img.clampedToExtent()
        let zero = CIVector(x: 0, y: 0, z: 0, w: 0)
        let one = CIVector(x: 0, y: 0, z: 0, w: 1)
        let r = base.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: 1, y: 0, z: 0, w: 0),
            "inputGVector": zero, "inputBVector": zero, "inputAVector": one, "inputBiasVector": zero
        ])
        let g = base.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": zero, "inputGVector": CIVector(x: 0, y: 1, z: 0, w: 0),
            "inputBVector": zero, "inputAVector": one, "inputBiasVector": zero
        ]).transformed(by: scaled(1 + amount * 0.5))
        let b = base.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": zero, "inputGVector": zero,
            "inputBVector": CIVector(x: 0, y: 0, z: 1, w: 0), "inputAVector": one, "inputBiasVector": zero
        ]).transformed(by: scaled(1 + amount))
        return r.applyingFilter("CIMaximumCompositing", parameters: [kCIInputBackgroundImageKey: g])
            .applyingFilter("CIMaximumCompositing", parameters: [kCIInputBackgroundImageKey: b])
            .cropped(to: ext)
    }

    private static func halation(_ img: CIImage, amount: CGFloat, ext: CGRect, short: CGFloat) -> CIImage {
        let lumaVec = CIVector(x: 0.2126, y: 0.7152, z: 0.0722, w: 0)
        let lum = img.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": lumaVec, "inputGVector": lumaVec, "inputBVector": lumaVec,
            "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1),
            "inputBiasVector": CIVector(x: 0, y: 0, z: 0, w: 0)
        ])
        let highlights = lum.applyingFilter("CIToneCurve", parameters: [
            "inputPoint0": CIVector(x: 0, y: 0),
            "inputPoint1": CIVector(x: 0.45, y: 0),
            "inputPoint2": CIVector(x: 0.7, y: 0.15),
            "inputPoint3": CIVector(x: 0.9, y: 0.6),
            "inputPoint4": CIVector(x: 1, y: 1)
        ])
        let glow = highlights.clampedToExtent()
            .applyingGaussianBlur(sigma: Double(short * 0.012))
            .cropped(to: ext)
            .applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: amount, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: amount * 0.22, y: 0, z: 0, w: 0),
                "inputBVector": CIVector(x: amount * 0.08, y: 0, z: 0, w: 0),
                "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1),
                "inputBiasVector": CIVector(x: 0, y: 0, z: 0, w: 0)
            ])
        return glow.applyingFilter("CIScreenBlendMode", parameters: [kCIInputBackgroundImageKey: img]).cropped(to: ext)
    }

    private static func lightLeak(_ img: CIImage, leak: LightLeak, ext: CGRect) -> CIImage {
        let w = ext.width
        let h = ext.height
        let long = max(w, h)
        let pos: CIVector
        switch leak.corner {
        case .topLeft: pos = CIVector(x: 0, y: h)
        case .topRight: pos = CIVector(x: w, y: h)
        case .bottomLeft: pos = CIVector(x: 0, y: 0)
        case .bottomRight: pos = CIVector(x: w, y: 0)
        case .left: pos = CIVector(x: 0, y: h * 0.6)
        case .right: pos = CIVector(x: w, y: h * 0.4)
        }
        let c = hsvToRgb(V3(leak.hue, 0.85, 1)) * leak.strength
        let core = hsvToRgb(V3(leak.hue + 20, 0.5, 1)) * leak.strength
        let wide = radial(pos, r0: 0, r1: long * 0.65,
                          c0: CIColor(red: CGFloat(c.x), green: CGFloat(c.y), blue: CGFloat(c.z)),
                          c1: CIColor(red: 0, green: 0, blue: 0)).cropped(to: ext)
        let hot = radial(pos, r0: 0, r1: long * 0.25,
                         c0: CIColor(red: CGFloat(core.x), green: CGFloat(core.y), blue: CGFloat(core.z)),
                         c1: CIColor(red: 0, green: 0, blue: 0)).cropped(to: ext)
        return hot.applyingFilter("CIScreenBlendMode", parameters: [
            kCIInputBackgroundImageKey: wide.applyingFilter("CIScreenBlendMode", parameters: [kCIInputBackgroundImageKey: img])
        ]).cropped(to: ext)
    }

    private static func grain(_ img: CIImage, amount: CGFloat, size: CGFloat, chroma: CGFloat,
                              ext: CGRect, short: CGFloat, seed: CGFloat) -> CIImage {
        let a = min(amount, 1.2) * 0.7
        let ch = min(max(chroma, 0), 1)
        let px = max(1, short / 1400 * size)
        let mid = 0.5 - a / 2
        var n = noise(seed: seed).applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: a, y: 0, z: 0, w: 0),
            "inputGVector": CIVector(x: a * (1 - ch), y: a * ch, z: 0, w: 0),
            "inputBVector": CIVector(x: a * (1 - ch), y: 0, z: a * ch, w: 0),
            "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0),
            "inputBiasVector": CIVector(x: mid, y: mid, z: mid, w: 1)
        ])
        n = n.transformed(by: CGAffineTransform(scaleX: px, y: px))
        if px > 1.5 {
            n = n.applyingGaussianBlur(sigma: Double(px * 0.35))
        }
        n = n.cropped(to: ext)
        return n.applyingFilter("CISoftLightBlendMode", parameters: [kCIInputBackgroundImageKey: img]).cropped(to: ext)
    }

    private static func dust(_ img: CIImage, amount: CGFloat, ext: CGRect, short: CGFloat, seed: CGFloat) -> CIImage {
        // Granelli radi: solo dove R+G sono entrambi quasi al massimo (~0,1% delle celle)
        let cell = max(2, short / 320)
        let k: CGFloat = 25
        let bias = -1.955 * k
        let row = CIVector(x: k, y: k, z: 0, w: 0)
        var d = noise(seed: seed * 3 + 11).applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": row,
            "inputGVector": row,
            "inputBVector": row,
            "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0),
            "inputBiasVector": CIVector(x: bias, y: bias, z: bias, w: 1)
        ])
        .applyingFilter("CIColorClamp", parameters: [
            "inputMinComponents": CIVector(x: 0, y: 0, z: 0, w: 1),
            "inputMaxComponents": CIVector(x: 1, y: 1, z: 1, w: 1)
        ])
        d = d.transformed(by: CGAffineTransform(scaleX: cell, y: cell))
            .applyingGaussianBlur(sigma: Double(cell * 0.25))
            .applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: amount, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: amount, z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: amount, w: 0),
                "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1),
                "inputBiasVector": CIVector(x: 0, y: 0, z: 0, w: 0)
            ])
            .cropped(to: ext)
        return d.applyingFilter("CIScreenBlendMode", parameters: [kCIInputBackgroundImageKey: img]).cropped(to: ext)
    }
}
