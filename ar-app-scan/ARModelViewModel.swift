//
//  ARModelViewModel.swift
//  ar-app-scan
//
//  Created by Diego Henrick on 17/11/25.
//

import Foundation
import FirebaseFirestore
import Combine

@MainActor
final class ARModelsViewModel: ObservableObject {
    @Published var models: [ARModelInfo] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    func load() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        let db = Firestore.firestore()

        do {
            let snapshot = try await db.collection("scannedItems").getDocuments()

            let items: [ARModelInfo] = snapshot.documents.compactMap { doc in
                let data = doc.data()

                let id = doc.documentID
                let name = data["name"] as? String ?? id

                let width = data["widthCm"] as? Double ?? 0
                let height = data["heightCm"] as? Double ?? 0
                let depth = data["depthCm"] as? Double ?? 0

                // assumindo que o usdz foi salvo em "models/<id>.usdz"
                let storagePath = "scannedItems/models/\(id).usdz"

                return ARModelInfo(
                    id: id,
                    name: name,
                    storagePath: storagePath,
                    widthCm: width,
                    heightCm: height,
                    depthCm: depth
                )
            }

            self.models = items
        } catch {
            print("🔥 Firestore error:", error)
            self.errorMessage = error.localizedDescription
        }

        isLoading = false
    }
}
