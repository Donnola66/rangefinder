import Foundation

/// Sistema combinabile in stile Hipstamatic: OBIETTIVO + PELLICOLA + FLASH.
/// Nomi e ricette sono originali (le combinazioni Hipstamatic sono proprietarie),
/// ma il meccanismo e il carattere sono gli stessi.

struct HipstaLens: Identifiable {
    let id: String
    let name: String
    let color: ColorRecipe
    let optics: OpticsRecipe
}

struct HipstaFilm: Identifiable {
    let id: String
    let name: String
    let color: ColorRecipe?
    let texture: TextureRecipe
    let frame: FrameStyle
    let vignette: Float
    let square: Bool
}

struct HipstaFlash: Identifiable {
    let id: String
    let name: String
    let flash: FlashRecipe?
}

enum HipstaTab: String, CaseIterable, Identifiable {
    case lens = "OBIETTIVO"
    case film = "PELLICOLA"
    case flash = "FLASH"
    var id: String { rawValue }
}

enum HipstaKit {

    static func stack(lens: HipstaLens, film: HipstaFilm, flash: HipstaFlash) -> LookStack {
        var colors: [ColorRecipe] = [lens.color]
        if let c = film.color { colors.append(c) }
        var optics = lens.optics
        optics.vignette += film.vignette
        return LookStack(id: "hipsta.\(lens.id).\(film.id).\(flash.id)",
                         colors: colors,
                         optics: optics,
                         texture: film.texture,
                         flash: flash.flash,
                         frame: film.frame,
                         aspect: film.square ? .r1x1 : nil)
    }

    static func lens(_ id: String) -> HipstaLens { lenses.first { $0.id == id } ?? lenses[0] }
    static func film(_ id: String) -> HipstaFilm { films.first { $0.id == id } ?? films[0] }
    static func flash(_ id: String) -> HipstaFlash { flashes.first { $0.id == id } ?? flashes[0] }

    private static func lens(_ id: String, _ name: String,
                             color: (inout ColorRecipe) -> Void,
                             optics: (inout OpticsRecipe) -> Void = { _ in }) -> HipstaLens {
        HipstaLens(id: id, name: name, color: ColorRecipe.make(color), optics: OpticsRecipe.make(optics))
    }

    private static func film(_ id: String, _ name: String,
                             color: ((inout ColorRecipe) -> Void)? = nil,
                             texture: (inout TextureRecipe) -> Void = { _ in },
                             frame: FrameStyle,
                             vignette: Float = 0,
                             square: Bool = true) -> HipstaFilm {
        HipstaFilm(id: id, name: name,
                   color: color.map { ColorRecipe.make($0) },
                   texture: TextureRecipe.make(texture),
                   frame: frame, vignette: vignette, square: square)
    }

    // MARK: - Obiettivi

    static let lenses: [HipstaLens] = [
        lens("neutro", "Neutro", color: { _ in }),

        lens("aurelio", "Aurelio", color: {
            $0.temperature = 0.15
            $0.saturation = 0.85
            $0.curve = pts((0, 0.05), (0.5, 0.53), (1, 0.96))
            $0.highlightTint = Tint(hue: 45, amount: 0.08)
        }, optics: {
            $0.vignette = 0.35
            $0.edgeBlur = 0.3
        }),

        lens("cobalto", "Cobalto", color: {
            $0.temperature = -0.2
            $0.saturation = 1.1
            $0.curve = pts((0, 0), (0.2, 0.14), (0.5, 0.5), (0.8, 0.86), (1, 1))
            $0.blueCurve = pts((0, 0.08), (1, 1))
            $0.shadowTint = Tint(hue: 220, amount: 0.08)
        }, optics: {
            $0.chromatic = 0.004
            $0.vignette = 0.3
        }),

        lens("lomo", "Lomo Rosso", color: {
            $0.saturation = 1.4
            $0.curve = pts((0, 0), (0.2, 0.13), (0.5, 0.5), (0.8, 0.88), (1, 1))
            $0.redCurve = pts((0, 0), (0.5, 0.56), (1, 1))
        }, optics: {
            $0.vignette = 0.6
            $0.edgeBlur = 0.2
        }),

        lens("ottone", "Ottone", color: {
            $0.temperature = 0.2
            $0.tint = -0.05
            $0.saturation = 0.9
            $0.curve = pts((0, 0), (0.25, 0.22), (0.5, 0.5), (0.75, 0.79), (1, 1))
            $0.shadowTint = Tint(hue: 30, amount: 0.05)
            $0.highlightTint = Tint(hue: 55, amount: 0.1)
        }, optics: {
            $0.vignette = 0.4
        }),

        lens("nebbia", "Nebbia", color: {
            $0.saturation = 0.8
            $0.curve = pts((0, 0.12), (0.5, 0.55), (1, 0.95))
        }, optics: {
            $0.bloom = 0.5
            $0.edgeBlur = 0.35
            $0.vignette = 0.15
        }),

        lens("plastica", "Plastica", color: {
            $0.saturation = 1.15
            $0.curve = pts((0, 0), (0.25, 0.21), (0.5, 0.5), (0.75, 0.8), (1, 1))
        }, optics: {
            $0.chromatic = 0.008
            $0.edgeBlur = 0.8
            $0.vignette = 0.55
            $0.bloom = 0.1
        }),

        lens("kristall", "Kristall", color: {
            $0.temperature = -0.08
            $0.saturation = 1.05
            $0.curve = pts((0, 0), (0.25, 0.22), (0.5, 0.5), (0.75, 0.79), (1, 1))
        }, optics: {
            $0.clarity = 0.6
            $0.vignette = 0.1
        }),

        lens("meridiano", "Meridiano", color: {
            $0.temperature = 0.25
            $0.saturation = 1.1
            $0.curve = pts((0, 0.03), (0.5, 0.53), (1, 0.98))
            $0.highlightTint = Tint(hue: 35, amount: 0.1)
        }, optics: {
            $0.bloom = 0.2
            $0.vignette = 0.25
        }),

        lens("notturno", "Notturno", color: {
            $0.exposure = -0.2
            $0.saturation = 0.8
            $0.curve = pts((0, 0), (0.3, 0.2), (0.6, 0.58), (1, 0.94))
            $0.shadowTint = Tint(hue: 195, amount: 0.1)
        }, optics: {
            $0.vignette = 0.5
        }),

        lens("cromo72", "Cromo 72", color: {
            $0.saturation = 1.2
            $0.curve = pts((0, 0), (0.2, 0.14), (0.5, 0.5), (0.8, 0.86), (1, 1))
            $0.redCurve = pts((0, 0), (0.25, 0.2), (0.75, 0.85), (1, 1))
            $0.greenCurve = pts((0, 0.05), (0.5, 0.55), (1, 0.95))
            $0.blueCurve = pts((0, 0.15), (0.5, 0.42), (1, 0.8))
        }, optics: {
            $0.vignette = 0.3
        }),

        lens("ghiaccio", "Ghiaccio", color: {
            $0.temperature = -0.25
            $0.saturation = 0.35
            $0.curve = pts((0, 0), (0.25, 0.21), (0.5, 0.5), (0.75, 0.8), (1, 1))
            $0.shadowTint = Tint(hue: 210, amount: 0.08)
        }, optics: {
            $0.vignette = 0.2
        }),

        lens("ruggine", "Ruggine", color: {
            $0.temperature = 0.1
            $0.saturation = 0.6
            $0.curve = pts((0, 0.04), (0.5, 0.5), (1, 0.93))
            $0.hsl = [
                .orange: HSLAdjust(sat: 0.3),
                .green: HSLAdjust(sat: -0.5),
                .blue: HSLAdjust(sat: -0.6)
            ]
            $0.shadowTint = Tint(hue: 20, amount: 0.05)
        }, optics: {
            $0.vignette = 0.3
        })
    ]

    // MARK: - Pellicole (colore + cornice + texture)

    static let films: [HipstaFilm] = [
        film("nessuna", "Nessuna", frame: .none, square: false),

        film("bianco", "Bianco", frame: .thinWhite),

        film("istantanea", "Istantanea", color: {
            $0.saturation = 0.95
            $0.black = V3(repeating: 0.04)
            $0.white = V3(repeating: 0.97)
        }, texture: {
            $0.grain = 0.1
        }, frame: .instant),

        film("crema", "Crema 69", color: {
            $0.temperature = 0.1
            $0.saturation = 0.85
            $0.highlightTint = Tint(hue: 48, amount: 0.06)
            $0.black = V3(0.06, 0.05, 0.03)
            $0.white = V3(0.97, 0.94, 0.86)
        }, texture: {
            $0.grain = 0.12
        }, frame: .cream),

        film("f35", "35 mm", texture: {
            $0.grain = 0.15
        }, frame: .film35),

        film("grana", "Grana Grossa", color: {
            $0.saturation = 0.9
        }, texture: {
            $0.grain = 0.55
            $0.grainSize = 1.6
            $0.dust = 0.5
        }, frame: .thickBlack),

        film("fuga", "Fuga di Luce", texture: {
            $0.grain = 0.15
            $0.lightLeak = LightLeak(hue: 20, strength: 0.6, corner: .topRight)
        }, frame: .thickBlack),

        film("neropieno", "Nero Pieno", color: {
            $0.monochrome = V3(0.35, 0.55, 0.10)
            $0.curve = pts((0, 0), (0.2, 0.1), (0.5, 0.5), (0.8, 0.9), (1, 1))
        }, texture: {
            $0.grain = 0.3
        }, frame: .thickBlack),

        film("medio", "Medio Formato", texture: {
            $0.grain = 0.12
        }, frame: .roughBlack, vignette: 0.1),

        film("polvere", "Polvere", color: {
            $0.black = V3(repeating: 0.05)
        }, texture: {
            $0.grain = 0.25
            $0.dust = 0.6
        }, frame: .thinWhite),

        film("ciano", "Cianotipia", color: {
            $0.monochrome = V3(0.3, 0.59, 0.11)
            $0.curve = pts((0, 0.03), (0.5, 0.5), (1, 0.97))
            $0.shadowTint = Tint(hue: 210, amount: 0.15)
            $0.highlightTint = Tint(hue: 200, amount: 0.05)
        }, texture: {
            $0.grain = 0.12
        }, frame: .cream),

        film("seppia20", "Seppia 1920", color: {
            $0.monochrome = V3(0.3, 0.59, 0.11)
            $0.curve = pts((0, 0.05), (0.5, 0.52), (1, 0.93))
            $0.shadowTint = Tint(hue: 28, amount: 0.12)
            $0.highlightTint = Tint(hue: 42, amount: 0.08)
        }, texture: {
            $0.grain = 0.3
            $0.dust = 0.35
        }, frame: .roughBlack, vignette: 0.2)
    ]

    // MARK: - Flash

    static let flashes: [HipstaFlash] = [
        HipstaFlash(id: "off", name: "Nessuno", flash: nil),
        HipstaFlash(id: "bianco", name: "Bianco", flash: FlashRecipe(color: V3(1, 1, 1), strength: 0.35)),
        HipstaFlash(id: "ambra", name: "Ambra", flash: FlashRecipe(color: V3(1, 0.7, 0.35), strength: 0.45)),
        HipstaFlash(id: "elettrico", name: "Elettrico", flash: FlashRecipe(color: V3(0.35, 0.6, 1), strength: 0.45)),
        HipstaFlash(id: "rosa", name: "Rosa", flash: FlashRecipe(color: V3(1, 0.45, 0.7), strength: 0.45)),
        HipstaFlash(id: "acido", name: "Acido", flash: FlashRecipe(color: V3(0.6, 1, 0.4), strength: 0.4))
    ]
}
