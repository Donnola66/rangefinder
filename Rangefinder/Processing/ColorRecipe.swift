import Foundation
import simd

/// Le 8 bande di tinta, come nel pannello HSL di Lightroom.
enum HueBand: Int, CaseIterable, Hashable {
    case red, orange, yellow, green, aqua, blue, purple, magenta

    var center: Float {
        switch self {
        case .red: return 0
        case .orange: return 30
        case .yellow: return 60
        case .green: return 120
        case .aqua: return 180
        case .blue: return 225
        case .purple: return 270
        case .magenta: return 315
        }
    }
}

struct HSLAdjust: Hashable {
    var hue: Float = 0   // spostamento in gradi
    var sat: Float = 0   // -1 ... +1
    var lum: Float = 0   // -1 ... +1
}

struct Tint: Hashable {
    var hue: Float       // gradi
    var amount: Float    // 0 ... ~0.2
}

/// Descrizione di una resa colore. Tutto ciò che è "per pixel" finisce
/// in una LUT 3D, applicata in tempo reale dalla GPU.
struct ColorRecipe {
    var temperature: Float = 0          // -1 freddo ... +1 caldo
    var tint: Float = 0                 // -1 verde ... +1 magenta
    var exposure: Float = 0             // stop
    var mixer: [V3]? = nil              // 3 righe, spazio lineare
    var monochrome: V3? = nil           // pesi R,G,B per il bianco e nero (spazio lineare)
    var hsl: [HueBand: HSLAdjust] = [:]
    var saturation: Float = 1
    var vibrance: Float = 0
    var curve: [P2] = []
    var redCurve: [P2] = []
    var greenCurve: [P2] = []
    var blueCurve: [P2] = []
    var shadowTint: Tint? = nil
    var highlightTint: Tint? = nil
    var black = V3(repeating: 0)        // punto del nero in uscita (sbiadito / matte)
    var white = V3(repeating: 1)        // punto del bianco in uscita

    static func make(_ build: (inout ColorRecipe) -> Void) -> ColorRecipe {
        var r = ColorRecipe()
        build(&r)
        return r
    }
}

/// Versione "precompilata" di una ricetta: curve e vettori calcolati una volta sola.
struct CompiledRecipe {
    private let r: ColorRecipe
    private let gains: V3
    private let master: ToneCurve?
    private let red: ToneCurve?
    private let green: ToneCurve?
    private let blue: ToneCurve?
    private let bandAdjust: [HSLAdjust]
    private let hasHSL: Bool
    private let shadowVec: V3
    private let highlightVec: V3
    private let hasSplit: Bool
    private let monoWeights: V3?

    init(_ recipe: ColorRecipe) {
        r = recipe
        var g = V3(1 + 0.20 * recipe.temperature,
                   1 - 0.12 * recipe.tint,
                   1 - 0.20 * recipe.temperature)
        g /= max(simd_dot(g, kLuma), 0.001)
        gains = g
        master = ToneCurve(recipe.curve)
        red = ToneCurve(recipe.redCurve)
        green = ToneCurve(recipe.greenCurve)
        blue = ToneCurve(recipe.blueCurve)
        bandAdjust = HueBand.allCases.map { recipe.hsl[$0] ?? HSLAdjust() }
        hasHSL = !recipe.hsl.isEmpty
        if let s = recipe.shadowTint { shadowVec = hueVector(s.hue) * s.amount * 1.5 } else { shadowVec = .zero }
        if let h = recipe.highlightTint { highlightVec = hueVector(h.hue) * h.amount * 1.5 } else { highlightVec = .zero }
        hasSplit = recipe.shadowTint != nil || recipe.highlightTint != nil
        if let w = recipe.monochrome {
            monoWeights = w / max(w.x + w.y + w.z, 0.001)
        } else {
            monoWeights = nil
        }
    }

    func apply(_ input: V3) -> V3 {
        // 1) spazio lineare: bilanciamento, esposizione, mixer, bianco e nero
        var lin = srgbToLinear(input) * gains
        if r.exposure != 0 { lin *= exp2f(r.exposure) }
        if let m = r.mixer, m.count == 3 {
            lin = V3(simd_dot(m[0], lin), simd_dot(m[1], lin), simd_dot(m[2], lin))
        }
        if let w = monoWeights {
            lin = V3(repeating: simd_dot(w, lin))
        }

        // 2) spazio gamma: colore selettivo, saturazione, curve
        var c = clamp01(linearToSrgb(lin))
        if monoWeights == nil {
            if hasHSL { c = applyHSL(c) }
            if r.saturation != 1 || r.vibrance != 0 {
                let y = simd_dot(c, kLuma)
                let mx = max(c.x, c.y, c.z)
                let mn = min(c.x, c.y, c.z)
                let s: Float = mx > 1e-5 ? (mx - mn) / mx : 0
                let f = max(0, r.saturation * (1 + r.vibrance * (1 - s)))
                c = V3(repeating: y) + (c - V3(repeating: y)) * f
                c = clamp01(c)
            }
        }
        if let m = master { c = V3(m(c.x), m(c.y), m(c.z)) }
        if let k = red { c.x = k(c.x) }
        if let k = green { c.y = k(c.y) }
        if let k = blue { c.z = k(c.z) }

        // 3) split toning: ombre e luci colorate
        if hasSplit {
            let y = clamp01(simd_dot(c, kLuma))
            c += shadowVec * ((1 - y) * (1 - y)) + highlightVec * (y * y)
        }

        // 4) punto del nero / bianco (effetto stampa, matte, istantanea)
        c = r.black + clamp01(c) * (r.white - r.black)
        return clamp01(c)
    }

    private func applyHSL(_ c: V3) -> V3 {
        var hsv = rgbToHsv(c)
        if hsv.y < 1e-4 { return c }
        var total: Float = 0
        var dh: Float = 0
        var ds: Float = 0
        var dl: Float = 0
        for band in HueBand.allCases {
            var d = abs(hsv.x - band.center)
            if d > 180 { d = 360 - d }
            let w = max(0, 1 - d / 60)
            if w > 0 {
                let a = bandAdjust[band.rawValue]
                total += w
                dh += w * a.hue
                ds += w * a.sat
                dl += w * a.lum
            }
        }
        guard total > 0 else { return c }
        dh /= total
        ds /= total
        dl /= total
        hsv.x += dh
        hsv.y = clamp01(hsv.y * (1 + ds))
        hsv.z = max(0, hsv.z * (1 + dl * hsv.y))
        return hsvToRgb(hsv)
    }
}

/// Costruisce i dati per CIColorCubeWithColorSpace (RGBA Float32, R più veloce).
enum LUTBuilder {
    static let dimension = 33

    static func cube(recipes: [ColorRecipe], intensity: Float) -> Data {
        let n = dimension
        let compiled = recipes.map { CompiledRecipe($0) }
        let k = clamp01(intensity)
        var data = [Float](repeating: 0, count: n * n * n * 4)
        let scale = 1 / Float(n - 1)
        var idx = 0
        for b in 0..<n {
            for g in 0..<n {
                for r in 0..<n {
                    let input = V3(Float(r) * scale, Float(g) * scale, Float(b) * scale)
                    var c = input
                    for recipe in compiled { c = recipe.apply(c) }
                    c = input + (c - input) * k
                    data[idx] = c.x
                    data[idx + 1] = c.y
                    data[idx + 2] = c.z
                    data[idx + 3] = 1
                    idx += 4
                }
            }
        }
        return data.withUnsafeBufferPointer { Data(buffer: $0) }
    }
}
