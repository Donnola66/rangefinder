import CoreImage
import Foundation

/// Cornici: istantanea, carta crema, pellicola 35 mm, bordi neri.
/// Tutte proporzionali al lato corto, quindi identiche in anteprima e a piena risoluzione.
enum FrameRenderer {

    static func apply(_ img: CIImage, style: FrameStyle) -> (image: CIImage, content: CGRect) {
        let w = img.extent.width
        let h = img.extent.height
        let u = min(w, h)

        switch style {
        case .none:
            return (img, img.extent)

        case .polaroid:
            return mat(img, l: u * 0.06, r: u * 0.06, t: u * 0.07, b: u * 0.30,
                       color: CIColor(red: 0.95, green: 0.94, blue: 0.91),
                       texture: 0.05, corner: 0,
                       edgeLine: CIColor(red: 0.80, green: 0.79, blue: 0.76))

        case .instant:
            return mat(img, l: u * 0.05, r: u * 0.05, t: u * 0.05, b: u * 0.18,
                       color: CIColor(red: 0.97, green: 0.97, blue: 0.95),
                       texture: 0.03, corner: 0,
                       edgeLine: CIColor(red: 0.85, green: 0.85, blue: 0.83))

        case .thinWhite:
            return mat(img, l: u * 0.035, r: u * 0.035, t: u * 0.035, b: u * 0.035,
                       color: CIColor(red: 1, green: 1, blue: 1),
                       texture: 0, corner: 0, edgeLine: nil)

        case .cream:
            return mat(img, l: u * 0.05, r: u * 0.05, t: u * 0.05, b: u * 0.05,
                       color: CIColor(red: 0.93, green: 0.89, blue: 0.80),
                       texture: 0.07, corner: u * 0.025, edgeLine: nil)

        case .thickBlack:
            return mat(img, l: u * 0.07, r: u * 0.07, t: u * 0.07, b: u * 0.07,
                       color: CIColor(red: 0.03, green: 0.03, blue: 0.03),
                       texture: 0, corner: u * 0.008, edgeLine: nil)

        case .film35:
            return film35(img, u: u)

        case .roughBlack:
            return rough(img, u: u)
        }
    }

    // MARK: - Passe-partout generico

    private static func mat(_ img: CIImage, l: CGFloat, r: CGFloat, t: CGFloat, b: CGFloat,
                            color: CIColor, texture: CGFloat, corner: CGFloat,
                            edgeLine: CIColor?) -> (image: CIImage, content: CGRect) {
        let w = img.extent.width
        let h = img.extent.height
        let l = l.rounded()
        let b = b.rounded()
        let canvas = CGRect(x: 0, y: 0, width: (w + l + r.rounded()), height: (h + t.rounded() + b))
        var bg = CIImage(color: color).cropped(to: canvas)
        if texture > 0 { bg = paper(bg, amount: texture) }

        let content = CGRect(x: l, y: b, width: w, height: h)
        if let line = edgeLine, corner == 0 {
            let lw = max(1, min(w, h) * 0.0015)
            bg = CIImage(color: line).cropped(to: content.insetBy(dx: -lw, dy: -lw)).composited(over: bg)
        }

        let placed = img.transformed(by: CGAffineTransform(translationX: l, y: b))
        let out: CIImage
        if corner > 0 {
            let mask = roundedRect(content, radius: corner, color: CIColor(red: 1, green: 1, blue: 1))
            out = placed.applyingFilter("CIBlendWithMask", parameters: [
                kCIInputBackgroundImageKey: bg,
                kCIInputMaskImageKey: mask
            ])
        } else {
            out = placed.composited(over: bg)
        }
        return (out.cropped(to: canvas), content)
    }

    // MARK: - 35 mm con perforazioni

    private static func film35(_ img: CIImage, u: CGFloat) -> (image: CIImage, content: CGRect) {
        let w = img.extent.width
        let h = img.extent.height
        let landscape = w >= h
        let band = (u * 0.13).rounded()
        let edge = (u * 0.045).rounded()
        let base = landscape
            ? mat(img, l: edge, r: edge, t: band, b: band, color: CIColor(red: 0.04, green: 0.035, blue: 0.03),
                  texture: 0, corner: u * 0.012, edgeLine: nil)
            : mat(img, l: band, r: band, t: edge, b: edge, color: CIColor(red: 0.04, green: 0.035, blue: 0.03),
                  texture: 0, corner: u * 0.012, edgeLine: nil)
        let canvas = base.image.extent

        // Un "dente" con il suo spazio, poi ripetuto all'infinito
        let holeLong = band * 0.30
        let holeShort = band * 0.42
        let period = (holeLong * 1.85).rounded()
        let holeColor = CIColor(red: 0.92, green: 0.90, blue: 0.84)
        let tileRect: CGRect
        let holeRect: CGRect
        if landscape {
            tileRect = CGRect(x: 0, y: 0, width: period, height: band)
            holeRect = CGRect(x: (period - holeLong) / 2, y: (band - holeShort) / 2, width: holeLong, height: holeShort)
        } else {
            tileRect = CGRect(x: 0, y: 0, width: band, height: period)
            holeRect = CGRect(x: (band - holeShort) / 2, y: (period - holeLong) / 2, width: holeShort, height: holeLong)
        }
        let hole = roundedRect(holeRect, radius: holeShort * 0.18, color: holeColor)
        let tile = hole.composited(over: CIImage(color: CIColor(red: 0, green: 0, blue: 0, alpha: 0)).cropped(to: tileRect))
        let tiled = tile.applyingFilter("CIAffineTile", parameters: [
            kCIInputTransformKey: NSValue(cgAffineTransform: .identity)
        ])

        let bandA: CIImage
        let bandB: CIImage
        if landscape {
            bandA = tiled.cropped(to: CGRect(x: 0, y: 0, width: canvas.width, height: band))
            bandB = tiled.transformed(by: CGAffineTransform(translationX: 0, y: canvas.height - band))
                .cropped(to: CGRect(x: 0, y: canvas.height - band, width: canvas.width, height: band))
        } else {
            bandA = tiled.cropped(to: CGRect(x: 0, y: 0, width: band, height: canvas.height))
            bandB = tiled.transformed(by: CGAffineTransform(translationX: canvas.width - band, y: 0))
                .cropped(to: CGRect(x: canvas.width - band, y: 0, width: band, height: canvas.height))
        }
        let out = bandA.composited(over: bandB.composited(over: base.image)).cropped(to: canvas)
        return (out, base.content)
    }

    // MARK: - Bordo nero irregolare

    private static func rough(_ img: CIImage, u: CGFloat) -> (image: CIImage, content: CGRect) {
        let w = img.extent.width
        let h = img.extent.height
        let pad = (u * 0.06).rounded()
        let canvas = CGRect(x: 0, y: 0, width: w + pad * 2, height: h + pad * 2)
        let content = CGRect(x: pad, y: pad, width: w, height: h)
        let black = CIImage(color: CIColor(red: 0.02, green: 0.02, blue: 0.02)).cropped(to: canvas)
        let placed = img.transformed(by: CGAffineTransform(translationX: pad, y: pad))

        // Maschera: rettangolo sfumato + rumore, poi soglia => bordo frastagliato
        let inner = content.insetBy(dx: u * 0.012, dy: u * 0.012)
        var mask = CIImage(color: CIColor(red: 1, green: 1, blue: 1)).cropped(to: inner)
            .composited(over: CIImage(color: CIColor(red: 0, green: 0, blue: 0)).cropped(to: canvas))
        mask = mask.clampedToExtent().applyingGaussianBlur(sigma: Double(u * 0.008)).cropped(to: canvas)
        let half = CIVector(x: 0.5, y: 0, z: 0, w: 0)
        let m = mask.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": half, "inputGVector": half, "inputBVector": half,
            "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1),
            "inputBiasVector": CIVector(x: 0, y: 0, z: 0, w: 0)
        ])
        let nv = CIVector(x: 0.2, y: 0, z: 0, w: 0)
        let n = LookEngine.noise(seed: 3)
            .applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": nv, "inputGVector": nv, "inputBVector": nv,
                "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0),
                "inputBiasVector": CIVector(x: 0.15, y: 0.15, z: 0.15, w: 1)
            ])
            .transformed(by: CGAffineTransform(scaleX: max(1, u / 260), y: max(1, u / 260)))
            .cropped(to: canvas)
        let k: CGFloat = 12
        let threshold = n.applyingFilter("CILinearDodgeBlendMode", parameters: [kCIInputBackgroundImageKey: m])
            .applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: k, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: k, y: 0, z: 0, w: 0),
                "inputBVector": CIVector(x: k, y: 0, z: 0, w: 0),
                "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0),
                "inputBiasVector": CIVector(x: 0.5 - 0.5 * k, y: 0.5 - 0.5 * k, z: 0.5 - 0.5 * k, w: 1)
            ])
            .applyingFilter("CIColorClamp", parameters: [
                "inputMinComponents": CIVector(x: 0, y: 0, z: 0, w: 1),
                "inputMaxComponents": CIVector(x: 1, y: 1, z: 1, w: 1)
            ])
            .cropped(to: canvas)

        let out = placed.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: black,
            kCIInputMaskImageKey: threshold
        ]).cropped(to: canvas)
        return (out, inner)
    }

    // MARK: - Utilità

    private static func roundedRect(_ rect: CGRect, radius: CGFloat, color: CIColor) -> CIImage {
        let f = CIFilter(name: "CIRoundedRectangleGenerator", parameters: [
            "inputExtent": CIVector(cgRect: rect),
            "inputRadius": radius,
            "inputColor": color
        ])
        return f?.outputImage?.cropped(to: rect) ?? CIImage(color: color).cropped(to: rect)
    }

    /// Leggera texture di carta (moltiplica per rumore a bassa ampiezza)
    private static func paper(_ bg: CIImage, amount: CGFloat) -> CIImage {
        let ext = bg.extent
        let n = LookEngine.noise(seed: 7)
            .applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: amount, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: amount, y: 0, z: 0, w: 0),
                "inputBVector": CIVector(x: amount, y: 0, z: 0, w: 0),
                "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0),
                "inputBiasVector": CIVector(x: 1 - amount, y: 1 - amount, z: 1 - amount, w: 1)
            ])
            .transformed(by: CGAffineTransform(scaleX: max(1, ext.width / 900), y: max(1, ext.width / 900)))
            .cropped(to: ext)
        return n.applyingFilter("CIMultiplyCompositing", parameters: [kCIInputBackgroundImageKey: bg]).cropped(to: ext)
    }
}
