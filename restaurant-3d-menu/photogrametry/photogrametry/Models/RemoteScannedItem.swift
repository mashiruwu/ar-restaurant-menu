//
//  RemoteScannedItem.swift
//  photogrametry
//
//  Created by Diego Henrick on 16/11/25.
//

//struct RemoteScannedItem: Identifiable {
//    let id: String
//    let name: String
//    let widthCm: Double
//    let heightCm: Double
//    let depthCm: Double
//}

import FirebaseStorage

struct RemoteScannedItem: Identifiable {
    let id: String            // nome da pasta (ex: o ID do item)
    let folderRef: StorageReference
}
