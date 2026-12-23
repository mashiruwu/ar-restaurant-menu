import ARKit
import Combine
import RealityKit
import SceneKit
import SwiftUI

/// Loads a 3D file, brings it to real size and sets it down centred on y = 0.
@MainActor enum DishModel {
    struct Problem: Error {}

    static func load(_ url: URL, heightCm: Double?) async throws -> ModelEntity {
        var loaded: Entity?
        for try await entity in Entity.loadAsync(contentsOf: url).values { loaded = entity; break }
        guard let entity = loaded else { throw Problem() }
        let raw = entity.visualBounds(relativeTo: nil)
        guard raw.extents.max() > 0, raw.extents.max().isFinite else { throw Problem() }
        entity.scale *= RealSize.scale(height: raw.extents.y, widest: raw.extents.max(), heightCm: heightCm)
        let box = entity.visualBounds(relativeTo: nil)
        entity.position -= SIMD3(box.center.x, box.min.y, box.center.z)
        let holder = ModelEntity()
        holder.addChild(entity)
        holder.addChild(shadow(box.extents))
        // The touch box lets people drag and turn the dish.
        holder.collision = CollisionComponent(shapes: [.generateBox(size: box.extents).offsetBy(translation: [0, box.extents.y / 2, 0])])
        return holder
    }

    static func heightCm(_ url: URL) async -> Double? {
        guard let model = try? await load(url, heightCm: nil), let entity = model.children.first else { return nil }
        return (Double(entity.visualBounds(relativeTo: nil).extents.y) * 1000).rounded() / 10
    }

    /// A soft dark spot under the dish, so it sits on the table instead of floating.
    private static func shadow(_ size: SIMD3<Float>) -> Entity {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128))
        let image = renderer.image { context in
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor.black.withAlphaComponent(0.5).cgColor, UIColor.black.withAlphaComponent(0).cgColor] as CFArray, locations: [0.35, 1])!
            context.cgContext.drawRadialGradient(gradient, startCenter: CGPoint(x: 64, y: 64), startRadius: 0, endCenter: CGPoint(x: 64, y: 64), endRadius: 64, options: [])
        }
        guard let cgImage = image.cgImage, let texture = try? TextureResource.generate(from: cgImage, options: .init(semantic: .color)) else { return Entity() }
        var material = UnlitMaterial()
        material.color = .init(tint: .white, texture: .init(texture))
        material.blending = .transparent(opacity: .init(scale: 1, texture: .init(texture)))
        let plane = ModelEntity(mesh: .generatePlane(width: size.x * 1.25, depth: size.z * 1.25), materials: [material])
        plane.position.y = 0.0005
        return plane
    }

    /// A picture of a 3D file for the menu, when there is no photo.
    nonisolated static func picture(of url: URL) async -> Data? {
        guard let scene = try? SCNScene(url: url), let device = MTLCreateSystemDefaultDevice() else { return nil }
        let (low, high) = scene.rootNode.boundingBox
        let size = SIMD3(high.x - low.x, high.y - low.y, high.z - low.z), middle = SIMD3(low.x + high.x, low.y + high.y, low.z + high.z) / 2
        let radius = max(max(size.x, size.z) * 0.57, size.y * 0.6); guard radius > 0, radius.isFinite else { return nil }
        let camera = SCNNode(); camera.camera = SCNCamera(); camera.camera?.fieldOfView = 32; camera.camera?.zNear = Double(radius) * 0.1; camera.camera?.zFar = Double(radius) * 20
        camera.simdPosition = middle + simd_normalize(SIMD3(0.5, 0.6, 1)) * radius * 3.9; camera.simdLook(at: middle); scene.rootNode.addChildNode(camera)
        let light = SCNNode(); light.light = SCNLight(); light.light?.type = .directional; light.light?.intensity = 1100; light.eulerAngles = SCNVector3(-0.9, 0.6, 0); scene.rootNode.addChildNode(light)
        scene.background.contents = UIColor.clear; scene.lightingEnvironment.contents = UIColor.white; scene.lightingEnvironment.intensity = 1.5
        let renderer = SCNRenderer(device: device, options: nil); renderer.scene = scene; renderer.pointOfView = camera
        return renderer.snapshot(atTime: 0, with: CGSize(width: 600, height: 600), antialiasingMode: .multisampling4X).pngData()
    }
}

/// The dish turning on the screen, no camera needed.
struct SpinView: UIViewRepresentable {
    let url: URL
    let heightCm: Double?
    let onReady: (Bool) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        view.environment.background = .color(.clear); view.environment.lighting.intensityExponent = -2; view.backgroundColor = .clear; view.isOpaque = false
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pan))
        pan.delegate = context.coordinator; view.addGestureRecognizer(pan)
        context.coordinator.spins = !reduceMotion
        context.coordinator.show(url, heightCm: heightCm, in: view, onReady: onReady)
        return view
    }
    func updateUIView(_ view: ARView, context: Context) {}
    static func dismantleUIView(_ view: ARView, coordinator: Coordinator) { coordinator.stop() }

    @MainActor final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private var dish: ModelEntity?
        private var updates: (any Cancellable)?
        private var angle: Float = -0.5
        private var isHeld = false
        private var frames = 0
        var spins = true

        func show(_ url: URL, heightCm: Double?, in view: ARView, onReady: @escaping (Bool) -> Void) {
            Task { [self] in
                guard let dish = try? await DishModel.load(url, heightCm: heightCm) else { onReady(false); return }
                self.dish = dish
                let box = dish.children.first?.visualBounds(relativeTo: nil) ?? dish.visualBounds(relativeTo: nil)
                let radius = max(max(box.extents.x, box.extents.z) * 0.57, box.extents.y * 0.6, 0.01) // Room to turn without touching the edges.
                let anchor = AnchorEntity(world: .zero); anchor.addChild(dish)
                for (direction, power) in [(SIMD3<Float>(1, 1.6, 1.4), Float(1700)), (SIMD3<Float>(-1.4, 0.8, 0.6), 500), (SIMD3<Float>(0, 0.7, -1.5), 400)] {
                    let light = DirectionalLight(); light.light.intensity = power; light.look(at: .zero, from: direction, relativeTo: nil); anchor.addChild(light)
                }
                let camera = PerspectiveCamera(); camera.camera.fieldOfViewInDegrees = 32; camera.camera.near = 0.005
                let middle = SIMD3<Float>(0, box.extents.y / 2, 0)
                camera.look(at: middle, from: middle + simd_normalize(SIMD3<Float>(0, 0.55, 1)) * radius * 3.7, relativeTo: nil)
                anchor.addChild(camera); view.scene.addAnchor(anchor)
                turn()
                updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
                    MainActor.assumeIsolated { self?.spin(event.deltaTime, onReady: onReady) }
                }
            }
        }
        private func spin(_ time: TimeInterval, onReady: (Bool) -> Void) {
            frames += 1
            if frames == 30 { onReady(true) } // The still picture stays until the first frames are drawn.
            if spins, !isHeld { angle += Float(time) * 0.45; turn() }
        }
        private func turn() { dish?.orientation = simd_quatf(angle: angle, axis: [0, 1, 0]) }
        @objc func pan(_ gesture: UIPanGestureRecognizer) {
            isHeld = gesture.state == .began || gesture.state == .changed
            angle += Float(gesture.translation(in: gesture.view).x) * 0.012; gesture.setTranslation(.zero, in: gesture.view); turn()
        }
        /// Sideways turns the dish; up and down still scrolls the page.
        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard let pan = gesture as? UIPanGestureRecognizer else { return true }
            let speed = pan.velocity(in: pan.view); return abs(speed.x) > abs(speed.y)
        }
        func stop() { updates?.cancel(); updates = nil }
    }
}
