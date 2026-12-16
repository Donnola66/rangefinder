import CoreGraphics
import Foundation

/// Effetti ottici (applicati sull'immagine, non nella LUT).
struct OpticsRecipe {
    var clarity: Float = 0          // micro-contrasto "3D pop" 0...1
    var vignette: Float = 0         // 0...1
    var vignetteRadius: Float = 1   // 0.5 stretto ... 1.5 largo
    var edgeBlur: Float = 0         // sfocatura ai bordi (obiettivi giocattolo) 0...1
    var chromatic: Float = 0        // aberrazione cromatica, frazione (0.002...0.01)
    var bloom: Float = 0            // bagliore diffuso 0...1
    var halation: Float = 0         // alone rosso sulle luci (pellicole cinema) 0...1

    static func make(_ build: (inout OpticsRecipe) -> Void) -> OpticsRecipe {
        var o = OpticsRecipe()
        build(&o)
        return o
    }
}

enum LeakCorner {
    case topLeft, topRight, bottomLeft, bottomRight, left, right
}

struct LightLeak {
    var hue: Float
    var strength: Float
    var corner: LeakCorner
}

/// Grana, polvere, fughe di luce.
struct TextureRecipe {
    var grain: Float = 0            // 0...1
    var grainSize: Float = 1        // 1 = fine, 2 = grossa
    var grainColor: Float = 0       // 0 monocromatica ... 1 cromatica
    var dust: Float = 0             // 0...1
    var lightLeak: LightLeak? = nil

    static func make(_ build: (inout TextureRecipe) -> Void) -> TextureRecipe {
        var t = TextureRecipe()
        build(&t)
        return t
    }
}

/// Flash colorato in stile Hipstamatic.
struct FlashRecipe {
    var color: V3
    var strength: Float
}

enum FrameStyle {
    case none
    case polaroid        // cornice istantanea classica, bordo inferiore alto
    case instant         // istantanea con bordo inferiore più sottile
    case thinWhite       // filetto bianco
    case cream           // carta crema, angoli arrotondati
    case film35          // pellicola 35 mm con perforazioni
    case thickBlack      // bordo nero spesso
    case roughBlack      // bordo nero irregolare (medio formato / negativo limato)
}

enum AspectRatio: String, CaseIterable, Identifiable {
    case r4x3 = "4:3"
    case r3x2 = "3:2"
    case r1x1 = "1:1"
    case r16x9 = "16:9"

    var id: String { rawValue }

    /// lato lungo / lato corto
    var longOverShort: CGFloat {
        switch self {
        case .r4x3: return 4.0 / 3.0
        case .r3x2: return 1.5
        case .r1x1: return 1
        case .r16x9: return 16.0 / 9.0
        }
    }

    var next: AspectRatio {
        let all = AspectRatio.allCases
        let i = all.firstIndex(of: self) ?? 0
        return all[(i + 1) % all.count]
    }
}

/// Tutto ciò che definisce un "look" completo.
struct LookStack {
    var id: String
    var colors: [ColorRecipe]
    var optics = OpticsRecipe()
    var texture = TextureRecipe()
    var flash: FlashRecipe? = nil
    var frame: FrameStyle = .none
    var aspect: AspectRatio? = nil
}

/// Regolazioni dell'utente sopra il look.
struct Adjustments: Equatable {
    var intensity: Double = 1
    var grain: Double = 1
    var vignette: Double = 1

    static let thumbnail = Adjustments(intensity: 1, grain: 0, vignette: 1)
}

enum LookCategory: String, CaseIterable, Identifiable {
    case leica, fuji, polaroid, film, hipsta

    var id: String { rawValue }

    var title: String {
        switch self {
        case .leica: return "LEICA"
        case .fuji: return "FUJIFILM"
        case .polaroid: return "POLAROID"
        case .film: return "PELLICOLA"
        case .hipsta: return "HIPSTA"
        }
    }
}

struct Look: Identifiable {
    let id: String
    let name: String
    let category: LookCategory
    let stack: LookStack
}
