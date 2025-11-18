//
//  FirebaseUploader.swift
//  ar-app-scan
//
//  Created by Diego Henrick on 16/11/25.
//

import FirebaseStorage
import FirebaseFirestore

actor FirebaseUploader {
    static let shared = FirebaseUploader()

    private let storage = Storage.storage()
    private let db = Firestore.firestore()

    func upload(item: ScannedItem, images: [UIImage]) async throws -> [String] {
        var urls: [String] = []

        for (index, image) in images.enumerated() {
            guard let data = image.jpegData(compressionQuality: 0.9) else { continue }

            let ref = storage.reference()
                .child("scannedItems/\(item.id)/photo\(index).jpg")

            let meta = StorageMetadata()
            meta.contentType = "image/jpeg"

            let _ = try await ref.putDataAsync(data, metadata: meta)
            let url = try await ref.downloadURL()
            urls.append(url.absoluteString)
        }

        return urls
    }

    func saveMetadata(item: ScannedItem) async throws {
        try db.collection("scannedItems")
            .document(item.id)
            .setData(from: item)
    }
}
