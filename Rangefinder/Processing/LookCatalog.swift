import Foundation

/// Catalogo dei look. I valori sono emulazioni costruite a mano
/// (curve, colore selettivo, split toning, grana, ottica):
/// riproducono il carattere delle rese originali, non le ricette proprietarie.
enum LookCatalog {

    static func looks(for category: LookCategory) -> [Look] {
        switch category {
        case .leica: return leica
        case .fuji: return fuji
        case .polaroid: return polaroid
        case .film: return film
        case .hipsta: return []
        }
    }

    // MARK: - Curve ricorrenti

    private static let curveNeutralS = pts((0, 0), (0.25, 0.23), (0.5, 0.5), (0.75, 0.78), (1, 1))
    private static let curveStrongS = pts((0, 0), (0.2, 0.14), (0.5, 0.5), (0.8, 0.86), (1, 1))
    private static let curveSoft = pts((0, 0.015), (0.25, 0.25), (0.5, 0.5), (0.75, 0.755), (1, 0.99))

    private static let bwNeutral = V3(0.30, 0.59, 0.11)

    private static func look(_ id: String,
                             _ name: String,
                             _ category: LookCategory,
                             color: (inout ColorRecipe) -> Void,
                             optics: (inout OpticsRecipe) -> Void = { _ in },
                             texture: (inout TextureRecipe) -> Void = { _ in },
                             frame: FrameStyle = .none,
                             aspect: AspectRatio? = nil) -> Look {
        let stack = LookStack(id: id,
                              colors: [ColorRecipe.make(color)],
                              optics: OpticsRecipe.make(optics),
                              texture: TextureRecipe.make(texture),
                              flash: nil,
                              frame: frame,
                              aspect: aspect)
        return Look(id: id, name: name, category: category, stack: stack)
    }

    // MARK: - LEICA

    static let leica: [Look] = [
        look("leica.standard", "Standard", .leica, color: {
            $0.temperature = 0.04
            $0.saturation = 1.04
            $0.curve = pts((0, 0), (0.2, 0.17), (0.5, 0.5), (0.8, 0.83), (1, 1))
            $0.hsl = [.red: HSLAdjust(sat: 0.05), .blue: HSLAdjust(sat: 0.05)]
        }, optics: {
            $0.clarity = 0.35
            $0.vignette = 0.12
        }, texture: {
            $0.grain = 0.08
            $0.grainSize = 0.8
        }),

        look("leica.vivid", "Vivid", .leica, color: {
            $0.temperature = 0.05
            $0.saturation = 1.2
            $0.vibrance = 0.15
            $0.curve = curveStrongS
            $0.hsl = [.green: HSLAdjust(hue: -4, sat: 0.1), .blue: HSLAdjust(sat: 0.15)]
        }, optics: {
            $0.clarity = 0.4
            $0.vignette = 0.15
        }, texture: {
            $0.grain = 0.06
        }),

        look("leica.natural", "Natural", .leica, color: {
            $0.saturation = 0.96
            $0.curve = pts((0, 0.01), (0.25, 0.24), (0.5, 0.5), (0.75, 0.77), (1, 0.99))
        }, optics: {
            $0.clarity = 0.25
            $0.vignette = 0.08
        }),

        look("leica.classic", "Classic", .leica, color: {
            $0.temperature = 0.07
            $0.saturation = 0.82
            $0.curve = pts((0, 0.03), (0.25, 0.23), (0.5, 0.5), (0.75, 0.78), (1, 0.97))
            $0.hsl = [
                .red: HSLAdjust(sat: -0.05, lum: -0.05),
                .yellow: HSLAdjust(sat: -0.1),
                .green: HSLAdjust(hue: -12, sat: -0.25),
                .blue: HSLAdjust(hue: -8, sat: -0.15)
            ]
            $0.shadowTint = Tint(hue: 200, amount: 0.03)
            $0.highlightTint = Tint(hue: 40, amount: 0.04)
        }, optics: {
            $0.clarity = 0.3
            $0.vignette = 0.18
        }, texture: {
            $0.grain = 0.12
        }),

        look("leica.contemporary", "Contemporary", .leica, color: {
            $0.temperature = -0.02
            $0.saturation = 0.9
            $0.curve = pts((0, 0), (0.22, 0.19), (0.5, 0.5), (0.8, 0.83), (1, 0.99))
            $0.hsl = [.orange: HSLAdjust(sat: 0.05), .blue: HSLAdjust(sat: -0.1)]
            $0.shadowTint = Tint(hue: 190, amount: 0.07)
            $0.highlightTint = Tint(hue: 35, amount: 0.05)
        }, optics: {
            $0.clarity = 0.4
            $0.vignette = 0.15
        }, texture: {
            $0.grain = 0.06
        }),

        look("leica.eternal", "Eternal", .leica, color: {
            $0.temperature = 0.02
            $0.saturation = 0.72
            $0.curve = pts((0, 0.05), (0.2, 0.2), (0.5, 0.49), (0.8, 0.8), (1, 0.95))
            $0.hsl = [
                .red: HSLAdjust(sat: -0.15),
                .orange: HSLAdjust(sat: 0.05),
                .green: HSLAdjust(hue: 15, sat: -0.3)
            ]
            $0.shadowTint = Tint(hue: 185, amount: 0.08)
            $0.highlightTint = Tint(hue: 38, amount: 0.06)
        }, optics: {
            $0.clarity = 0.2
            $0.vignette = 0.2
        }, texture: {
            $0.grain = 0.1
        }),

        look("leica.chrome", "Chrome", .leica, color: {
            $0.saturation = 0.92
            $0.curve = curveStrongS
            $0.hsl = [
                .red: HSLAdjust(sat: 0.1, lum: -0.1),
                .green: HSLAdjust(sat: -0.15),
                .blue: HSLAdjust(hue: -10, sat: 0.1, lum: -0.15)
            ]
        }, optics: {
            $0.clarity = 0.45
            $0.vignette = 0.2
        }, texture: {
            $0.grain = 0.1
        }),

        look("leica.mono", "Monochrom", .leica, color: {
            $0.monochrome = bwNeutral
            $0.curve = pts((0, 0), (0.2, 0.16), (0.5, 0.5), (0.8, 0.84), (1, 1))
        }, optics: {
            $0.clarity = 0.45
            $0.vignette = 0.15
        }, texture: {
            $0.grain = 0.18
            $0.grainSize = 0.9
        }),

        look("leica.monohc", "Mono HC", .leica, color: {
            $0.monochrome = V3(0.4, 0.5, 0.1)
            $0.curve = pts((0, 0), (0.18, 0.08), (0.5, 0.5), (0.82, 0.93), (1, 1))
        }, optics: {
            $0.clarity = 0.55
            $0.vignette = 0.25
        }, texture: {
            $0.grain = 0.22
        }),

        look("leica.selenium", "Selenio", .leica, color: {
            $0.monochrome = V3(0.33, 0.56, 0.11)
            $0.curve = curveNeutralS
            $0.shadowTint = Tint(hue: 285, amount: 0.05)
            $0.highlightTint = Tint(hue: 30, amount: 0.02)
            $0.black = V3(0.02, 0.015, 0.025)
        }, optics: {
            $0.clarity = 0.4
            $0.vignette = 0.18
        }, texture: {
            $0.grain = 0.15
        }),

        look("leica.sepia", "Seppia", .leica, color: {
            $0.monochrome = bwNeutral
            $0.curve = curveSoft
            $0.shadowTint = Tint(hue: 30, amount: 0.10)
            $0.highlightTint = Tint(hue: 42, amount: 0.08)
            $0.black = V3(repeating: 0.03)
            $0.white = V3(repeating: 0.97)
        }, optics: {
            $0.clarity = 0.3
            $0.vignette = 0.25
        }, texture: {
            $0.grain = 0.15
        }),

        look("leica.blue", "Blu", .leica, color: {
            $0.monochrome = bwNeutral
            $0.curve = curveNeutralS
            $0.shadowTint = Tint(hue: 215, amount: 0.1)
            $0.highlightTint = Tint(hue: 200, amount: 0.04)
        }, optics: {
            $0.clarity = 0.35
            $0.vignette = 0.18
        }, texture: {
            $0.grain = 0.12
        })
    ]

    // MARK: - FUJIFILM

    static let fuji: [Look] = [
        look("fuji.provia", "Provia", .fuji, color: {
            $0.saturation = 1.06
            $0.curve = pts((0, 0), (0.25, 0.235), (0.5, 0.5), (0.75, 0.775), (1, 1))
            $0.hsl = [.blue: HSLAdjust(sat: 0.05)]
        }, texture: {
            $0.grain = 0.05
        }),

        look("fuji.velvia", "Velvia", .fuji, color: {
            $0.saturation = 1.32
            $0.vibrance = 0.15
            $0.curve = pts((0, 0), (0.2, 0.15), (0.5, 0.5), (0.8, 0.86), (1, 1))
            $0.hsl = [
                .red: HSLAdjust(sat: 0.1, lum: -0.05),
                .green: HSLAdjust(hue: -6, sat: 0.2),
                .blue: HSLAdjust(hue: 8, sat: 0.25, lum: -0.1),
                .magenta: HSLAdjust(sat: 0.2)
            ]
        }, optics: {
            $0.clarity = 0.2
            $0.vignette = 0.05
        }),

        look("fuji.astia", "Astia", .fuji, color: {
            $0.temperature = 0.02
            $0.saturation = 1.08
            $0.curve = pts((0, 0.01), (0.25, 0.25), (0.5, 0.5), (0.75, 0.76), (1, 0.99))
            $0.hsl = [.orange: HSLAdjust(sat: -0.05, lum: 0.05), .blue: HSLAdjust(sat: 0.1)]
        }),

        look("fuji.cc", "Classic Chrome", .fuji, color: {
            $0.temperature = 0.01
            $0.saturation = 0.78
            $0.curve = pts((0, 0), (0.18, 0.13), (0.5, 0.48), (0.8, 0.82), (1, 0.98))
            $0.hsl = [
                .red: HSLAdjust(hue: 6, sat: -0.2),
                .orange: HSLAdjust(sat: -0.1),
                .yellow: HSLAdjust(hue: -4, sat: -0.25),
                .green: HSLAdjust(hue: -14, sat: -0.35),
                .aqua: HSLAdjust(sat: -0.2),
                .blue: HSLAdjust(hue: -12, sat: -0.25, lum: -0.1)
            ]
            $0.shadowTint = Tint(hue: 200, amount: 0.03)
        }, optics: {
            $0.vignette = 0.1
        }, texture: {
            $0.grain = 0.1
        }),

        look("fuji.cn", "Classic Neg", .fuji, color: {
            $0.saturation = 0.85
            $0.curve = pts((0, 0.01), (0.2, 0.14), (0.5, 0.49), (0.8, 0.85), (1, 0.97))
            $0.hsl = [
                .red: HSLAdjust(hue: -8),
                .orange: HSLAdjust(hue: -5),
                .yellow: HSLAdjust(hue: -8, sat: -0.15),
                .green: HSLAdjust(hue: 18, sat: -0.25),
                .blue: HSLAdjust(sat: -0.1)
            ]
            $0.shadowTint = Tint(hue: 175, amount: 0.07)
            $0.highlightTint = Tint(hue: 30, amount: 0.05)
            $0.black = V3(0.01, 0.02, 0.02)
        }, optics: {
            $0.vignette = 0.08
        }, texture: {
            $0.grain = 0.15
            $0.grainColor = 0.2
        }),

        look("fuji.nn", "Nostalgic Neg", .fuji, color: {
            $0.temperature = 0.06
            $0.curve = pts((0, 0.02), (0.25, 0.24), (0.5, 0.51), (0.75, 0.78), (1, 0.98))
            $0.hsl = [
                .red: HSLAdjust(sat: 0.1),
                .yellow: HSLAdjust(sat: 0.1),
                .blue: HSLAdjust(sat: -0.1)
            ]
            $0.shadowTint = Tint(hue: 15, amount: 0.03)
            $0.highlightTint = Tint(hue: 40, amount: 0.09)
        }, optics: {
            $0.vignette = 0.1
        }, texture: {
            $0.grain = 0.12
        }),

        look("fuji.reala", "Reala Ace", .fuji, color: {
            $0.saturation = 1.04
            $0.curve = pts((0, 0), (0.25, 0.225), (0.5, 0.5), (0.75, 0.785), (1, 1))
            $0.hsl = [.green: HSLAdjust(sat: -0.05)]
        }),

        look("fuji.pronegHi", "Pro Neg Hi", .fuji, color: {
            $0.saturation = 0.95
            $0.curve = pts((0, 0), (0.25, 0.22), (0.5, 0.5), (0.75, 0.78), (1, 1))
            $0.hsl = [.orange: HSLAdjust(sat: -0.03, lum: 0.04)]
        }),

        look("fuji.pronegStd", "Pro Neg Std", .fuji, color: {
            $0.saturation = 0.9
            $0.curve = curveSoft
            $0.hsl = [.orange: HSLAdjust(lum: 0.04)]
        }),

        look("fuji.eterna", "Eterna", .fuji, color: {
            $0.saturation = 0.65
            $0.curve = pts((0, 0.05), (0.25, 0.27), (0.5, 0.5), (0.75, 0.72), (1, 0.93))
            $0.hsl = [.orange: HSLAdjust(sat: 0.05), .green: HSLAdjust(hue: 8, sat: -0.2)]
            $0.shadowTint = Tint(hue: 190, amount: 0.06)
        }, texture: {
            $0.grain = 0.08
        }),

        look("fuji.bleach", "Bleach Bypass", .fuji, color: {
            $0.saturation = 0.38
            $0.curve = pts((0, 0), (0.2, 0.12), (0.5, 0.5), (0.8, 0.88), (1, 1))
            $0.shadowTint = Tint(hue: 200, amount: 0.03)
        }, optics: {
            $0.clarity = 0.4
            $0.vignette = 0.15
        }, texture: {
            $0.grain = 0.12
        }),

        look("fuji.acros", "Acros", .fuji, color: {
            $0.monochrome = V3(0.29, 0.61, 0.10)
            $0.curve = pts((0, 0), (0.2, 0.155), (0.5, 0.5), (0.8, 0.85), (1, 1))
        }, optics: {
            $0.clarity = 0.3
        }, texture: {
            $0.grain = 0.25
            $0.grainSize = 0.9
        }),

        look("fuji.acrosR", "Acros+R", .fuji, color: {
            $0.monochrome = V3(0.62, 0.33, 0.05)
            $0.curve = pts((0, 0), (0.2, 0.15), (0.5, 0.5), (0.8, 0.86), (1, 1))
        }, optics: {
            $0.clarity = 0.3
        }, texture: {
            $0.grain = 0.25
            $0.grainSize = 0.9
        }),

        look("fuji.acrosYe", "Acros+Ye", .fuji, color: {
            $0.monochrome = V3(0.42, 0.50, 0.08)
            $0.curve = pts((0, 0), (0.2, 0.155), (0.5, 0.5), (0.8, 0.85), (1, 1))
        }, optics: {
            $0.clarity = 0.3
        }, texture: {
            $0.grain = 0.25
            $0.grainSize = 0.9
        }),

        look("fuji.acrosG", "Acros+G", .fuji, color: {
            $0.monochrome = V3(0.22, 0.68, 0.10)
            $0.curve = pts((0, 0), (0.2, 0.155), (0.5, 0.5), (0.8, 0.85), (1, 1))
        }, optics: {
            $0.clarity = 0.3
        }, texture: {
            $0.grain = 0.25
            $0.grainSize = 0.9
        }),

        look("fuji.mono", "Monochrome", .fuji, color: {
            $0.monochrome = bwNeutral
            $0.curve = curveNeutralS
        }, texture: {
            $0.grain = 0.1
        }),

        look("fuji.sepia", "Sepia", .fuji, color: {
            $0.monochrome = bwNeutral
            $0.curve = curveSoft
            $0.shadowTint = Tint(hue: 32, amount: 0.09)
            $0.highlightTint = Tint(hue: 40, amount: 0.07)
        }, texture: {
            $0.grain = 0.1
        })
    ]

    // MARK: - POLAROID

    static let polaroid: [Look] = [
        look("polaroid.600", "600", .polaroid, color: {
            $0.temperature = 0.08
            $0.tint = 0.04
            $0.saturation = 0.88
            $0.curve = pts((0, 0.07), (0.25, 0.28), (0.5, 0.52), (0.75, 0.76), (1, 0.94))
            $0.hsl = [
                .red: HSLAdjust(sat: 0.05),
                .yellow: HSLAdjust(sat: 0.05),
                .green: HSLAdjust(hue: 12, sat: -0.2),
                .blue: HSLAdjust(hue: -10, sat: -0.15)
            ]
            $0.shadowTint = Tint(hue: 200, amount: 0.05)
            $0.highlightTint = Tint(hue: 50, amount: 0.08)
            $0.black = V3(0.06, 0.06, 0.09)
            $0.white = V3(0.97, 0.95, 0.88)
        }, optics: {
            $0.vignette = 0.3
            $0.edgeBlur = 0.25
            $0.bloom = 0.25
            $0.halation = 0.05
        }, texture: {
            $0.grain = 0.1
            $0.grainColor = 0.3
        }, frame: .polaroid, aspect: .r1x1),

        look("polaroid.sx70", "SX-70", .polaroid, color: {
            $0.temperature = 0.14
            $0.saturation = 0.75
            $0.curve = pts((0, 0.09), (0.25, 0.3), (0.5, 0.52), (0.75, 0.74), (1, 0.92))
            $0.hsl = [.green: HSLAdjust(hue: 10, sat: -0.3), .blue: HSLAdjust(sat: -0.25)]
            $0.shadowTint = Tint(hue: 25, amount: 0.07)
            $0.highlightTint = Tint(hue: 45, amount: 0.1)
            $0.black = V3(0.10, 0.07, 0.06)
            $0.white = V3(0.96, 0.92, 0.82)
        }, optics: {
            $0.vignette = 0.35
            $0.edgeBlur = 0.45
            $0.bloom = 0.35
        }, texture: {
            $0.grain = 0.12
            $0.grainColor = 0.3
        }, frame: .polaroid, aspect: .r1x1),

        look("polaroid.itype", "i-Type", .polaroid, color: {
            $0.temperature = 0.05
            $0.curve = pts((0, 0.04), (0.25, 0.25), (0.5, 0.51), (0.75, 0.78), (1, 0.97))
            $0.shadowTint = Tint(hue: 210, amount: 0.04)
            $0.highlightTint = Tint(hue: 45, amount: 0.05)
            $0.black = V3(0.04, 0.04, 0.06)
        }, optics: {
            $0.vignette = 0.2
            $0.bloom = 0.15
        }, texture: {
            $0.grain = 0.08
        }, frame: .polaroid, aspect: .r1x1),

        look("polaroid.bw", "B&W", .polaroid, color: {
            $0.monochrome = V3(0.32, 0.58, 0.10)
            $0.curve = pts((0, 0.06), (0.25, 0.27), (0.5, 0.52), (0.75, 0.77), (1, 0.95))
            $0.shadowTint = Tint(hue: 220, amount: 0.02)
            $0.highlightTint = Tint(hue: 45, amount: 0.03)
        }, optics: {
            $0.vignette = 0.35
            $0.edgeBlur = 0.3
            $0.bloom = 0.15
        }, texture: {
            $0.grain = 0.2
        }, frame: .polaroid, aspect: .r1x1),

        look("polaroid.expired", "Scaduta", .polaroid, color: {
            $0.tint = 0.1
            $0.saturation = 0.7
            $0.curve = pts((0, 0.1), (0.3, 0.32), (0.6, 0.6), (1, 0.88))
            $0.redCurve = pts((0, 0.06), (0.5, 0.55), (1, 0.98))
            $0.greenCurve = pts((0, 0.05), (0.5, 0.5), (1, 0.92))
            $0.blueCurve = pts((0, 0.12), (0.5, 0.45), (1, 0.85))
            $0.shadowTint = Tint(hue: 300, amount: 0.06)
            $0.highlightTint = Tint(hue: 55, amount: 0.1)
        }, optics: {
            $0.vignette = 0.45
            $0.edgeBlur = 0.3
            $0.bloom = 0.3
        }, texture: {
            $0.grain = 0.25
            $0.grainColor = 0.5
            $0.dust = 0.3
            $0.lightLeak = LightLeak(hue: 15, strength: 0.5, corner: .topRight)
        }, frame: .polaroid, aspect: .r1x1)
    ]

    // MARK: - PELLICOLA (stock classici)

    static let film: [Look] = [
        look("film.portra400", "Portra 400", .film, color: {
            $0.temperature = 0.05
            $0.saturation = 0.92
            $0.curve = pts((0, 0.02), (0.25, 0.245), (0.5, 0.51), (0.75, 0.77), (1, 0.98))
            $0.hsl = [
                .red: HSLAdjust(sat: -0.08),
                .orange: HSLAdjust(hue: 2, sat: -0.05, lum: 0.05),
                .green: HSLAdjust(hue: -6, sat: -0.15),
                .blue: HSLAdjust(hue: -6, sat: -0.1)
            ]
            $0.shadowTint = Tint(hue: 190, amount: 0.03)
            $0.highlightTint = Tint(hue: 40, amount: 0.04)
        }, texture: {
            $0.grain = 0.18
            $0.grainColor = 0.2
        }),

        look("film.gold200", "Gold 200", .film, color: {
            $0.temperature = 0.12
            $0.saturation = 1.08
            $0.curve = pts((0, 0.02), (0.25, 0.24), (0.5, 0.51), (0.75, 0.79), (1, 0.98))
            $0.hsl = [.yellow: HSLAdjust(hue: -3, sat: 0.15)]
            $0.highlightTint = Tint(hue: 45, amount: 0.07)
        }, optics: {
            $0.vignette = 0.1
        }, texture: {
            $0.grain = 0.18
            $0.grainColor = 0.25
        }),

        look("film.ektar", "Ektar 100", .film, color: {
            $0.saturation = 1.25
            $0.vibrance = 0.1
            $0.curve = curveNeutralS
            $0.hsl = [.red: HSLAdjust(sat: 0.15), .blue: HSLAdjust(hue: 4, sat: 0.2)]
        }, texture: {
            $0.grain = 0.06
        }),

        look("film.kodachrome", "Kodachrome", .film, color: {
            $0.saturation = 1.15
            $0.curve = pts((0, 0), (0.2, 0.14), (0.5, 0.49), (0.8, 0.85), (1, 0.99))
            $0.hsl = [
                .red: HSLAdjust(hue: 3, sat: 0.15, lum: -0.08),
                .yellow: HSLAdjust(sat: 0.2),
                .green: HSLAdjust(hue: -8, sat: -0.05),
                .blue: HSLAdjust(hue: -4, sat: 0.1, lum: -0.12)
            ]
            $0.shadowTint = Tint(hue: 220, amount: 0.03)
        }, optics: {
            $0.vignette = 0.12
        }, texture: {
            $0.grain = 0.1
        }),

        look("film.ektachrome", "Ektachrome", .film, color: {
            $0.temperature = -0.04
            $0.saturation = 1.12
            $0.curve = curveNeutralS
            $0.hsl = [.blue: HSLAdjust(sat: 0.2)]
            $0.shadowTint = Tint(hue: 220, amount: 0.03)
        }, texture: {
            $0.grain = 0.05
        }),

        look("film.cinestill", "800T", .film, color: {
            $0.temperature = -0.18
            $0.tint = 0.05
            $0.saturation = 0.95
            $0.curve = pts((0, 0.02), (0.25, 0.23), (0.5, 0.5), (0.75, 0.79), (1, 0.98))
            $0.shadowTint = Tint(hue: 195, amount: 0.06)
        }, optics: {
            $0.halation = 0.7
            $0.bloom = 0.15
        }, texture: {
            $0.grain = 0.25
            $0.grainColor = 0.35
        }),

        look("film.trix", "Tri-X 400", .film, color: {
            $0.monochrome = bwNeutral
            $0.curve = pts((0, 0), (0.18, 0.11), (0.5, 0.5), (0.82, 0.89), (1, 1))
        }, optics: {
            $0.clarity = 0.3
            $0.vignette = 0.15
        }, texture: {
            $0.grain = 0.38
            $0.grainSize = 1.3
        }),

        look("film.hp5", "HP5", .film, color: {
            $0.monochrome = V3(0.32, 0.58, 0.10)
            $0.curve = pts((0, 0.02), (0.25, 0.23), (0.5, 0.5), (0.75, 0.78), (1, 0.99))
        }, optics: {
            $0.vignette = 0.1
        }, texture: {
            $0.grain = 0.3
            $0.grainSize = 1.2
        })
    ]
}
