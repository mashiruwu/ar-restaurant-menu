import ARKit
import AVFoundation
import RealityKit
import SwiftUI

/// The real table through the camera, with dishes set on it at real size.
struct TableView: View {
    let dishes: [Dish]
    @State private var current: Dish
    @State private var table = Table()
    @State private var access = AVCaptureDevice.authorizationStatus(for: .video)
    @Environment(MenuStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    init(dishes: [Dish], first: Dish) { self.dishes = dishes.filter(\.hasModel); _current = State(initialValue: first) }
    static var isSupported: Bool { ARWorldTrackingConfiguration.isSupported }
    /// The simulator has no camera; debug builds there show only the controls.
    private var isPreview: Bool {
        #if DEBUG
        Demo.scene == "table" && !Self.isSupported
        #else
        false
        #endif
    }

    var body: some View {
        ZStack {
            if isPreview { LinearGradient(colors: [Color(white: 0.8), .brown], startPoint: .top, endPoint: .bottom).ignoresSafeArea() }
            else if access == .authorized { TableCamera(table: table).ignoresSafeArea() }
            else { StateView(mood: .calm, title: String(localized: "The camera shows your table"), text: String(localized: "Allow the camera in Settings to see dishes in front of you.")) {
                Button("Open Settings") { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) }.buttonStyle(PrimaryButton())
            }.background(Design.Colors.paper).opacity(access == .notDetermined ? 0 : 1) }
            VStack {
                HStack(spacing: Design.Space.s) {
                    Spacer()
                    if table.count > 0 { roundButton("trash", "Clear the table") { table.clear() } }
                    roundButton("xmark", "Close") { dismiss() }
                }.padding(.horizontal, Design.Space.l)
                if access == .authorized || isPreview, let hint = table.hint { Text(hint).font(.headline).padding(.horizontal, Design.Space.l).padding(.vertical, Design.Space.m).background(.regularMaterial, in: .capsule).transition(.opacity) }
                Spacer()
                if access == .authorized || isPreview { shelf }
            }.padding(.vertical, Design.Space.s).animation(.easeOut(duration: 0.16), value: table.hint)
        }
        .task {
            if isPreview { await serve(current); return }
            if access == .notDetermined { _ = await AVCaptureDevice.requestAccess(for: .video); access = AVCaptureDevice.authorizationStatus(for: .video) }
            if access == .authorized { await serve(current) }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in access = AVCaptureDevice.authorizationStatus(for: .video) }
    }

    private var shelf: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Design.Space.s) {
                ForEach(dishes) { dish in
                    Button { current = dish; Task { await serve(dish) } } label: {
                        VStack(spacing: 4) {
                            DishFace(dish: dish).frame(width: 84, height: 66).clipShape(.rect(cornerRadius: Design.Radius.tile))
                            Text(dish.name).font(.caption.bold()).foregroundStyle(Design.Colors.ink).lineLimit(1).frame(width: 84)
                        }
                        .padding(6).background(Design.Colors.card, in: .rect(cornerRadius: Design.Radius.card))
                        .overlay { RoundedRectangle(cornerRadius: Design.Radius.card).stroke(dish.id == current.id ? Design.Colors.primary : .clear, lineWidth: 3) }
                    }.buttonStyle(.plain).accessibilityHint("Puts this dish on the table")
                }
            }.padding(.horizontal, Design.Space.l)
        }
    }

    private func serve(_ dish: Dish) async {
        guard let url = store.modelURL(dish) else { return }
        await table.serve(url, heightCm: dish.heightCm)
    }

    private func roundButton(_ icon: String, _ label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: icon).font(.headline).foregroundStyle(Design.Colors.ink).frame(width: 48, height: 48).background(.regularMaterial, in: .circle) }
            .accessibilityLabel(label)
    }
}

private struct TableCamera: UIViewRepresentable {
    let table: Table
    func makeUIView(context: Context) -> ARView { table.open() }
    func updateUIView(_ view: ARView, context: Context) {}
    static func dismantleUIView(_ view: ARView, coordinator: ()) { view.session.pause() }
}

/// Places dishes: each new one waits until a surface is found in the middle of the screen.
@MainActor @Observable final class Table: NSObject, ARSessionDelegate {
    private(set) var count = 0
    private(set) var hint: String?
    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var waiting: ModelEntity?
    @ObservationIgnored private var lastTry = 0.0

    func open() -> ARView {
        let view = ARView(frame: .zero)
        self.view = view
        let settings = ARWorldTrackingConfiguration(); settings.planeDetection = [.horizontal]; settings.environmentTexturing = .automatic
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.personSegmentationWithDepth) { settings.frameSemantics.insert(.personSegmentationWithDepth) }
        view.session.delegate = self; view.session.run(settings)
        let coach = ARCoachingOverlayView(); coach.session = view.session; coach.goal = .horizontalPlane; coach.frame = view.bounds; coach.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(coach)
        return view
    }

    func serve(_ url: URL, heightCm: Double?) async {
        hint = String(localized: "Bringing your dish…")
        do { waiting = try await DishModel.load(url, heightCm: heightCm); hint = String(localized: "Point at the table") }
        catch { hint = String(localized: "This 3D file couldn't be opened") }
    }

    func clear() { view?.scene.anchors.removeAll(); count = 0; hint = String(localized: "Choose a dish below") }

    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let time = frame.timestamp
        MainActor.assumeIsolated { place(at: time) }
    }
    private func place(at time: Double) {
        guard let view, let dish = waiting, time - lastTry > 0.2 else { return }
        lastTry = time
        let middle = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        guard let spot = view.raycast(from: middle, allowing: .existingPlaneGeometry, alignment: .horizontal).first ?? view.raycast(from: middle, allowing: .estimatedPlane, alignment: .horizontal).first else { return }
        waiting = nil
        let anchor = AnchorEntity(world: SIMD3(spot.worldTransform.columns.3.x, spot.worldTransform.columns.3.y, spot.worldTransform.columns.3.z))
        anchor.addChild(dish); view.scene.addAnchor(anchor)
        view.installGestures([.translation, .rotation], for: dish) // No pinch: the size is the real one.
        count += 1; UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        hint = String(localized: "Real size. Drag to move it.")
        Task { try? await Task.sleep(for: .seconds(4)); if waiting == nil, hint == String(localized: "Real size. Drag to move it.") { hint = nil } }
    }
}
