import AVFoundation
import SwiftUI

struct CameraScreen: View {
    @StateObject private var model = CameraViewModel()

    var body: some View {
        CameraContent(model: model, camera: model.camera)
    }
}

private struct CameraContent: View {
    @ObservedObject var model: CameraViewModel
    @ObservedObject var camera: CameraManager
    @Environment(\.scenePhase) private var scenePhase

    @State private var focusPoint: CGPoint?
    @State private var focusToken = UUID()
    @State private var hideToken = UUID()
    @State private var bias: Float = 0
    @State private var dragStartBias: Float = 0
    @State private var isDragging = false
    @State private var pinchStart: CGFloat?
    @State private var showAdjust = false
    @State private var showSettings = false

    private var rotation: Angle {
        switch camera.orientation {
        case .landscapeLeft: return .degrees(90)
        case .landscapeRight: return .degrees(-90)
        case .portraitUpsideDown: return .degrees(180)
        default: return .degrees(0)
        }
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                preview
                Spacer(minLength: 4)
                LookStrip(model: model, rotation: rotation)
                CategoryStrip(selected: $model.category)
                    .padding(.top, 2)
                bottomBar
            }

            if camera.authorizationDenied { deniedView }
        }
        .overlay(alignment: .top) {
            if let message = model.message {
                Text(message)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.cameraYellow))
                    .padding(.top, 56)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .statusBarHidden(true)
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.3), value: camera.orientation)
        .onAppear { model.start() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.start()
            } else if phase == .background {
                model.stop()
            }
        }
        .onChange(of: model.focusResetCounter) { _, _ in
            withAnimation { focusPoint = nil }
            bias = 0
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet(model: model, camera: camera)
        }
    }

    // MARK: - Barra superiore

    private var topBar: some View {
        HStack(spacing: 4) {
            Button {
                model.cycleFlash()
            } label: {
                Image(systemName: flashIcon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(camera.flashMode == .off ? Color.white : Color.cameraYellow)
                    .frame(width: 40, height: 40)
                    .rotationEffect(rotation)
            }

            Button {
                model.cycleAspect()
            } label: {
                Text(model.effectiveAspect.rawValue)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .overlay(Capsule().stroke(Color.white.opacity(0.7), lineWidth: 1))
                    .rotationEffect(rotation)
            }
            .opacity(model.forcedAspect == nil ? 1 : 0.4)
            .disabled(model.forcedAspect != nil)

            Spacer(minLength: 8)

            Text(model.currentTitle.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .kerning(0.8)
                .foregroundStyle(Color.cameraYellow)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Spacer(minLength: 8)

            Button {
                withAnimation(.easeOut(duration: 0.2)) { showAdjust.toggle() }
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(showAdjust ? Color.cameraYellow : Color.white)
                    .frame(width: 40, height: 40)
                    .rotationEffect(rotation)
            }

            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 40, height: 40)
                    .rotationEffect(rotation)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 48)
    }

    private var flashIcon: String {
        switch camera.flashMode {
        case .on: return "bolt.fill"
        case .auto: return "bolt.badge.a.fill"
        default: return "bolt.slash.fill"
        }
    }

    // MARK: - Mirino

    private var preview: some View {
        GeometryReader { _ in
            ZStack {
                CameraPreview(renderer: model.renderer)

                if model.showGrid { GridOverlay() }

                if let p = focusPoint {
                    FocusSquare(bias: bias)
                        .position(p)
                        .id(focusToken)
                        .allowsHitTesting(false)
                }

                if model.blink {
                    Color.black.allowsHitTesting(false)
                }

                VStack(spacing: 10) {
                    Spacer()
                    if showAdjust {
                        AdjustPanel(adjustments: $model.adjustments)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                    ZoomControl(camera: camera, rotation: rotation)
                }
                .padding(.bottom, 10)
            }
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { location in
                handleTap(location)
            }
            .gesture(dragGesture)
            .simultaneousGesture(pinchGesture)
        }
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .clipped()
    }

    private func handleTap(_ location: CGPoint) {
        if showAdjust {
            withAnimation(.easeOut(duration: 0.2)) { showAdjust = false }
            return
        }
        guard let devicePoint = model.renderer.devicePoint(for: location) else { return }
        camera.focus(at: devicePoint)
        bias = 0
        focusPoint = location
        focusToken = UUID()
        scheduleFocusHide()
    }

    private func scheduleFocusHide() {
        let token = UUID()
        hideToken = token
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            if hideToken == token && !isDragging {
                withAnimation(.easeOut(duration: 0.3)) { focusPoint = nil }
            }
        }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                if !isDragging {
                    isDragging = true
                    dragStartBias = bias
                }
                let vertical = abs(value.translation.height) > abs(value.translation.width)
                if vertical, focusPoint != nil {
                    bias = max(-2, min(2, dragStartBias - Float(value.translation.height / 120)))
                    camera.setExposureBias(bias)
                }
            }
            .onEnded { value in
                isDragging = false
                let dx = value.translation.width
                if abs(dx) > abs(value.translation.height), abs(dx) > 60 {
                    withAnimation(.easeOut(duration: 0.25)) {
                        model.shiftCategory(dx < 0 ? 1 : -1)
                    }
                }
                if focusPoint != nil { scheduleFocusHide() }
            }
    }

    private var pinchGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                if pinchStart == nil { pinchStart = camera.currentFactor }
                camera.setZoom(factor: (pinchStart ?? 1) * value.magnification, animated: false)
            }
            .onEnded { _ in pinchStart = nil }
    }

    // MARK: - Barra inferiore

    private var bottomBar: some View {
        HStack {
            Button {
                if let url = URL(string: "photos-redirect://") { UIApplication.shared.open(url) }
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 7).fill(Color.white.opacity(0.1))
                    if let photo = model.lastPhoto {
                        Image(uiImage: photo)
                            .resizable()
                            .scaledToFill()
                    }
                    if model.savingCount > 0 {
                        Color.black.opacity(0.35)
                        ProgressView().tint(.white)
                    }
                }
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.white.opacity(0.25), lineWidth: 1))
                .rotationEffect(rotation)
            }

            Spacer()

            ShutterButton { model.capture() }

            Spacer()

            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                camera.switchCamera()
            } label: {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color.white)
                    .frame(width: 52, height: 52)
                    .background(Circle().fill(Color.white.opacity(0.12)))
                    .rotationEffect(rotation)
            }
        }
        .padding(.horizontal, 30)
        .frame(height: 108)
    }

    // MARK: - Permessi

    private var deniedView: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.fill")
                .font(.system(size: 40))
                .foregroundStyle(Color.cameraYellow)
            Text("Rangefinder ha bisogno dell'accesso alla fotocamera.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
            Button("Apri Impostazioni") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.cameraYellow)
            .foregroundStyle(.black)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
    }
}
