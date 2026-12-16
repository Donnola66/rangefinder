import Foundation
import simd

typealias V3 = SIMD3<Float>
typealias P2 = SIMD2<Float>

/// Coefficienti di luminanza Rec.709
let kLuma = V3(0.2126, 0.7152, 0.0722)

@inline(__always) func clamp01(_ x: Float) -> Float { min(max(x, 0), 1) }
@inline(__always) func clamp01(_ v: V3) -> V3 { simd_clamp(v, V3(repeating: 0), V3(repeating: 1)) }

@inline(__always) func srgbToLinear(_ c: Float) -> Float {
    c <= 0.04045 ? c / 12.92 : powf((c + 0.055) / 1.055, 2.4)
}

@inline(__always) func linearToSrgb(_ c: Float) -> Float {
    let x = max(c, 0)
    return x <= 0.0031308 ? x * 12.92 : 1.055 * powf(x, 1 / 2.4) - 0.055
}

@inline(__always) func srgbToLinear(_ v: V3) -> V3 {
    V3(srgbToLinear(v.x), srgbToLinear(v.y), srgbToLinear(v.z))
}

@inline(__always) func linearToSrgb(_ v: V3) -> V3 {
    V3(linearToSrgb(v.x), linearToSrgb(v.y), linearToSrgb(v.z))
}

/// RGB -> HSV (h in gradi 0...360, s e v 0...1)
func rgbToHsv(_ c: V3) -> V3 {
    let maxc = max(c.x, c.y, c.z)
    let minc = min(c.x, c.y, c.z)
    let d = maxc - minc
    var h: Float = 0
    if d > 1e-6 {
        if maxc == c.x {
            h = 60 * fmodf((c.y - c.z) / d, 6)
        } else if maxc == c.y {
            h = 60 * ((c.z - c.x) / d + 2)
        } else {
            h = 60 * ((c.x - c.y) / d + 4)
        }
    }
    if h < 0 { h += 360 }
    let s: Float = maxc > 1e-6 ? d / maxc : 0
    return V3(h, s, maxc)
}

func hsvToRgb(_ hsv: V3) -> V3 {
    var h = fmodf(hsv.x, 360)
    if h < 0 { h += 360 }
    let s = clamp01(hsv.y)
    let v = max(hsv.z, 0)
    let c = v * s
    let x = c * (1 - abs(fmodf(h / 60, 2) - 1))
    let m = v - c
    let rgb: V3
    switch Int(h / 60) {
    case 0: rgb = V3(c, x, 0)
    case 1: rgb = V3(x, c, 0)
    case 2: rgb = V3(0, c, x)
    case 3: rgb = V3(0, x, c)
    case 4: rgb = V3(x, 0, c)
    default: rgb = V3(c, 0, x)
    }
    return rgb + V3(repeating: m)
}

/// Vettore di colore a media zero per una tinta: aggiunto a un pixel lo colora
/// senza cambiarne (quasi) la luminosità. Usato per lo split toning.
func hueVector(_ hue: Float) -> V3 {
    let c = hsvToRgb(V3(hue, 1, 1))
    let m = (c.x + c.y + c.z) / 3
    return c - V3(repeating: m)
}

/// Curva tonale monotona (interpolazione cubica di Fritsch–Carlson):
/// passa esattamente per i punti dati e non crea "rimbalzi".
struct ToneCurve {
    private let xs: [Float]
    private let ys: [Float]
    private let ms: [Float]

    init?(_ points: [P2]) {
        guard points.count >= 2 else { return nil }
        let p = points.sorted { $0.x < $1.x }
        let x = p.map { $0.x }
        let y = p.map { $0.y }
        let n = p.count
        var d = [Float](repeating: 0, count: n - 1)
        for i in 0..<(n - 1) {
            d[i] = (y[i + 1] - y[i]) / max(x[i + 1] - x[i], 1e-6)
        }
        var m = [Float](repeating: 0, count: n)
        m[0] = d[0]
        m[n - 1] = d[n - 2]
        if n > 2 {
            for i in 1..<(n - 1) {
                m[i] = (d[i - 1] * d[i] <= 0) ? 0 : (d[i - 1] + d[i]) / 2
            }
        }
        for i in 0..<(n - 1) {
            if d[i] == 0 {
                m[i] = 0
                m[i + 1] = 0
                continue
            }
            let a = m[i] / d[i]
            let b = m[i + 1] / d[i]
            let s = a * a + b * b
            if s > 9 {
                let t = 3 / sqrtf(s)
                m[i] = t * a * d[i]
                m[i + 1] = t * b * d[i]
            }
        }
        xs = x
        ys = y
        ms = m
    }

    func callAsFunction(_ v: Float) -> Float {
        let n = xs.count
        if v <= xs[0] { return ys[0] }
        if v >= xs[n - 1] { return ys[n - 1] }
        var i = 0
        while i < n - 2 && v > xs[i + 1] { i += 1 }
        let h = xs[i + 1] - xs[i]
        let t = (v - xs[i]) / h
        let t2 = t * t
        let t3 = t2 * t
        let h00 = 2 * t3 - 3 * t2 + 1
        let h10 = t3 - 2 * t2 + t
        let h01 = -2 * t3 + 3 * t2
        let h11 = t3 - t2
        return h00 * ys[i] + h10 * h * ms[i] + h01 * ys[i + 1] + h11 * h * ms[i + 1]
    }
}

/// Scorciatoia per scrivere curve: pts((0,0), (0.5,0.52), (1,1))
func pts(_ p: (Float, Float)...) -> [P2] {
    p.map { P2($0.0, $0.1) }
}
