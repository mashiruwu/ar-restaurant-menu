//
//  ARViewContainer.swift
//  ar-app-scan
//
//  Created by Diego Henrick on 21/10/25.
//
import SwiftUI
import RealityKit
import ARKit
import FirebaseStorage

struct ARViewContainer: UIViewRepresentable {

    let storagePath: String
    let widthCm: Double
    let heightCm: Double
    let depthCm: Double

    func makeCoordinator() -> Coordinator {
        Coordinator(storagePath: storagePath,
                    widthCm: widthCm,
                    heightCm: heightCm,
                    depthCm: depthCm)
    }

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)

        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        config.environmentTexturing = .automatic
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            config.sceneReconstruction = .mesh
        }


        arView.session.run(config)

        let tapGesture = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap(_:))
        )
        arView.addGestureRecognizer(tapGesture)

        context.coordinator.arView = arView

        // já começa a baixar o modelo
        context.coordinator.loadModelIfNeeded()

        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        // se no futuro você quiser mudar o modelo dinamicamente,
        // dá pra comparar storagePath aqui e resetar o cache.
    }

    // MARK: - Coordinator

    class Coordinator: NSObject {
        weak var arView: ARView?

        let storagePath: String
        let widthCm: Double
        let heightCm: Double
        let depthCm: Double

        private var cachedModel: ModelEntity?
        private var isLoading = false
        private var loadError: Error?

        init(storagePath: String,
             widthCm: Double,
             heightCm: Double,
             depthCm: Double) {
            self.storagePath = storagePath
            self.widthCm = widthCm
            self.heightCm = heightCm
            self.depthCm = depthCm
        }

        // TAP
      @objc func handleTap(_ sender: UITapGestureRecognizer) {
          guard let arView = arView else { return }

          let tapLocation = sender.location(in: arView)

          // Query que só aceita plano JÁ DETECTADO
          guard let query = arView.makeRaycastQuery(
              from: tapLocation,
              allowing: .existingPlaneGeometry,
              alignment: .horizontal
          ) else {
              return
          }

          let results = arView.session.raycast(query)
          guard let firstResult = results.first else { return }

          placeModel(raycastResult: firstResult, in: arView)
      }


        private func place(model: ModelEntity, with transform: Transform, in arView: ARView) {
            let clone = model.clone(recursive: true)
            let anchor = AnchorEntity(world: transform.matrix)
            anchor.addChild(clone)
            arView.installGestures([.translation, .rotation, .scale], for: clone)
            arView.scene.addAnchor(anchor)
        }

      private func placeModel(raycastResult: ARRaycastResult, in arView: ARView) {
          if cachedModel == nil {
              // ... carrega o modelo se ainda não tiver
          }
          guard let cachedModel else { return }

          let modelClone = cachedModel.clone(recursive: true)

          // Anchor “amarrado” no raycastResult, mais estável que world transform solto
          let anchor = AnchorEntity(raycastResult: raycastResult)
          anchor.addChild(modelClone)

          arView.installGestures([.translation, .rotation, .scale], for: modelClone)
          arView.scene.addAnchor(anchor)
      }


        // MARK: - Carregar modelo

        func loadModelIfNeeded(onComplete: (() -> Void)? = nil) {
            if let _ = cachedModel {
                onComplete?()
                return
            }
            if isLoading {
                // simples: não enfileiro callback pra não complicar
                return
            }
            if let error = loadError {
                print("❌ Já tinha falhado antes:", error)
                return
            }

            isLoading = true

            let storage = Storage.storage()
            let ref = storage.reference(withPath: storagePath)

            let localURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("\(UUID().uuidString).usdz")

            print("⬇️ Baixando modelo de \(storagePath)…")

            ref.write(toFile: localURL) { [weak self] url, error in
                guard let self = self else { return }

                if let error {
                    self.isLoading = false
                    self.loadError = error
                    print("❌ Erro ao baixar modelo do Storage:", error)
                    return
                }

                guard let fileURL = url else {
                    self.isLoading = false
                    self.loadError = NSError(domain: "ARViewContainer",
                                             code: 0,
                                             userInfo: [NSLocalizedDescriptionKey: "URL local nil"])
                    print("❌ URL local do modelo é nil")
                    return
                }

                print("📂 Arquivo baixado em:", fileURL.path)


              // Carrega na main thread mesmo – RealityKit costuma exigir main thread
              do {
                  let modelEntity = try ModelEntity.loadModel(contentsOf: fileURL)

                  self.applyPhysicalScale(to: modelEntity)

                  self.cachedModel = modelEntity
                  self.isLoading = false
                  print("✅ Modelo carregado e escalado")
                  onComplete?()
              } catch {
                  self.isLoading = false
                  self.loadError = error
                  print("❌ Erro ao carregar ModelEntity do arquivo:", error)
              }

            }
        }

      private func applyPhysicalScale(to model: ModelEntity) {
          let bounds = model.visualBounds(relativeTo: nil)
          let size = bounds.extents  // em metros

          // Altura real em metros
          let targetHeightM = Float(heightCm / 100.0)

          guard size.y > 0 else {
              print("⚠️ Altura do modelo é 0, não dá pra escalar")
              return
          }

        let fudge: Float = 1.1
        let uniformScale = (targetHeightM / size.y) * fudge
        model.scale = SIMD3<Float>(repeating: uniformScale)


          print("📏 Altura modelo (m):", size.y,
                " target (m):", targetHeightM,
                " scale:", uniformScale)
      }

  }
}
