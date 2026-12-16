import AVFoundation
import SwiftUI

extension Color {
    /// Il giallo della Fotocamera di iOS
    static let cameraYellow = Color(red: 1.0, green: 0.84, blue: 0.04)
}

// MARK: - Pulsante di scatto

struct ShutterButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .stroke(Color.white, lineWidth: 4)
                    .frame(width: 78, height: 78)
                Circle()
                    .fill(Color.white)
                    .frame(width: 65, height: 65)
            }
        }
        .buttonStyle(ShutterStyle())
        .accessibilityLabel("Scatta")
    }
}

private struct ShutterStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - Zoom (.5  1×  2  3)

struct ZoomControl: View {
    @ObservedObject var camera: CameraManager
    let rotation: Angle

    var body: some View {
        if camera.zoomPresets.count > 1 {
            HStack(spacing: 4) {
                ForEach(camera.zoomPresets) { preset in
                    let active = preset.id == activeID
                    Button {
                        UISelectionFeedbackGenerator().selectionChanged()
                        camera.setZoom(factor: preset.factor, animated: true)
                    } label: {
                        Text(active ? label(camera.displayZoom, suffix: true) : label(preset.display, suffix: false))
                            .font(.system(size: active ? 12 : 10, weight: .bold))
                            .foregroundStyle(active ? Color.cameraYellow : Color.white)
                            .frame(width: active ? 38 : 30, height: active ? 38 : 30)
                            .background(Circle().fill(Color.black.opacity(0.55)))
                            .rotationEffect(rotation)
                    }
                    .frame(width: 40, height: 40)
                }
            }
            .padding(3)
            .background(Capsule().fill(Color.black.opacity(0.25)))
        }
    }

    private var activeID: CGFloat? {
        let current = camera.displayZoom
        return camera.zoomPresets.last { $0.display <= current + 0.05 }?.id ?? camera.zoomPresets.first?.id
    }

    private func label(_ value: CGFloat, suffix: Bool) -> String {
        var s: String
        if value < 0.95 {
            s = String(format: "%.1f", value)
            if s.hasPrefix("0") { s.removeFirst() }
        } else if abs(value - value.rounded()) < 0.05 {
            s = "\(Int(value.rounded()))"
        } else {
            s = String(format: "%.1f", value)
        }
        return suffix ? s + "×" : s
    }
}

// MARK: - Striscia dei look con miniature live

struct LookStrip: View {
    @ObservedObject var model: CameraViewModel
    let rotation: Angle

    var body: some View {
        VStack(spacing: 6) {
            if model.category == .hipsta {
                HStack(spacing: 20) {
                    ForEach(HipstaTab.allCases) { tab in
                        Button {
                            model.hipstaTab = tab
                        } label: {
                            Text(tab.rawValue)
                                .font(.system(size: 11, weight: .semibold))
                                .kerning(0.8)
                                .foregroundStyle(model.hipstaTab == tab ? Color.white : Color.white.opacity(0.45))
                        }
                    }
                }
                .frame(height: 16)
            }

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(model.stripItems) { item in
                            LookChip(name: item.name,
                                     image: model.thumbnails[item.id],
                                     selected: item.id == model.selectedStripID,
                                     rotation: rotation)
                                .id(item.id)
                                .onTapGesture {
                                    model.select(item.id)
                                    withAnimation(.easeOut(duration: 0.25)) {
                                        proxy.scrollTo(item.id, anchor: .center)
                                    }
                                }
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .onAppear { proxy.scrollTo(model.selectedStripID, anchor: .center) }
                .onChange(of: model.stripKey) { _, _ in
                    proxy.scrollTo(model.selectedStripID, anchor: .center)
                }
            }
            .frame(height: 80)
        }
    }
}

struct LookChip: View {
    let name: String
    let image: UIImage?
    let selected: Bool
    let rotation: Angle

    var body: some View {
        VStack(spacing: 5) {
            ZStack {
                RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.08))
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
            }
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 9))
            .overlay(
                RoundedRectangle(cornerRadius: 9)
                    .stroke(selected ? Color.cameraYellow : Color.clear, lineWidth: 2)
            )
            .rotationEffect(rotation)

            Text(name)
                .font(.system(size: 10, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? Color.cameraYellow : Color.white.opacity(0.8))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(width: 66)
        .contentShape(Rectangle())
    }
}

// MARK: - Categorie (come FOTO / VIDEO / RITRATTO)

struct CategoryStrip: View {
    @Binding var selected: LookCategory

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 22) {
                    ForEach(LookCategory.allCases) { category in
                        Text(category.title)
                            .font(.system(size: 13, weight: .semibold))
                            .kerning(0.6)
                            .foregroundStyle(category == selected ? Color.cameraYellow : Color.white)
                            .id(category)
                            .onTapGesture {
                                UISelectionFeedbackGenerator().selectionChanged()
                                selected = category
                            }
                    }
                }
                .padding(.horizontal, 150)
            }
            .scrollDisabled(true)
            .onAppear { proxy.scrollTo(selected, anchor: .center) }
            .onChange(of: selected) { _, value in
                withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo(value, anchor: .center) }
            }
        }
        .frame(height: 30)
    }
}

// MARK: - Quadrato di messa a fuoco con il "sole" dell'esposizione

struct FocusSquare: View {
    let bias: Float
    @State private var appeared = false

    var body: some View {
        HStack(spacing: 6) {
            Rectangle()
                .stroke(Color.cameraYellow, lineWidth: 1.2)
                .frame(width: 74, height: 74)
            Image(systemName: "sun.max.fill")
                .font(.system(size: 14))
                .foregroundStyle(Color.cameraYellow)
                .offset(y: CGFloat(-bias) * 18)
                .frame(width: 18, height: 74)
        }
        .offset(x: 12)
        .scaleEffect(appeared ? 1 : 1.3)
        .opacity(appeared ? 1 : 0)
        .onAppear {
            withAnimation(.easeOut(duration: 0.2)) { appeared = true }
        }
    }
}

// MARK: - Griglia regola dei terzi

struct GridOverlay: View {
    var body: some View {
        GeometryReader { g in
            Path { p in
                for i in 1...2 {
                    let x = g.size.width * CGFloat(i) / 3
                    p.move(to: CGPoint(x: x, y: 0))
                    p.addLine(to: CGPoint(x: x, y: g.size.height))
                    let y = g.size.height * CGFloat(i) / 3
                    p.move(to: CGPoint(x: 0, y: y))
                    p.addLine(to: CGPoint(x: g.size.width, y: y))
                }
            }
            .stroke(Color.white.opacity(0.35), lineWidth: 0.5)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Regolazioni

struct AdjustPanel: View {
    @Binding var adjustments: Adjustments

    var body: some View {
        VStack(spacing: 8) {
            row("Intensità", value: $adjustments.intensity, range: 0...1)
            row("Grana", value: $adjustments.grain, range: 0...2)
            row("Vignettatura", value: $adjustments.vignette, range: 0...2)
            Button("Ripristina") { adjustments = Adjustments() }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.cameraYellow)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(.ultraThinMaterial))
        .environment(\.colorScheme, .dark)
        .padding(.horizontal, 14)
    }

    private func row(_ title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 13))
                .frame(width: 92, alignment: .leading)
            Slider(value: value, in: range)
                .tint(Color.cameraYellow)
            Text("\(Int((value.wrappedValue * 100).rounded()))")
                .font(.system(size: 12, design: .monospaced))
                .frame(width: 34, alignment: .trailing)
        }
        .foregroundStyle(Color.white)
    }
}

// MARK: - Impostazioni

struct SettingsSheet: View {
    @ObservedObject var model: CameraViewModel
    @ObservedObject var camera: CameraManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Scatto") {
                    if !camera.resolutions.isEmpty {
                        Picker("Risoluzione", selection: Binding(
                            get: { camera.resolutionIndex },
                            set: { camera.setResolution($0) })) {
                            ForEach(camera.resolutions) { r in
                                Text(r.label).tag(r.id)
                            }
                        }
                    }
                    Toggle("Salva anche l'originale", isOn: $model.saveOriginal)
                    Toggle("Griglia", isOn: $model.showGrid)
                }
                Section("Come funziona") {
                    Text("Il look viene applicato dal vivo nel mirino con la stessa pipeline usata per lo scatto: quello che vedi è quello che salvi. Le foto vengono salvate in HEIC Display P3 con i dati EXIF.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text("Tocca per mettere a fuoco, poi trascina in verticale per l'esposizione. Pizzica per lo zoom, scorri in orizzontale sul mirino per cambiare categoria.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Impostazioni")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
