//
//  ScannedItem.swift
//  ar-app-scan
//
//  Created by Diego Henrick on 16/11/25.
//

import SwiftUI
import Foundation

struct ScannedItem: Identifiable, Codable {
    var id: String = UUID().uuidString
    var name: String
    var widthCm: Double
    var heightCm: Double
    var depthCm: Double
    var photoURLs: [String] // URLs no Firebase Storage
    var createdAt: Date = Date()
}
