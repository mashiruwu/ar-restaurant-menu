//
//  ARModelInfo.swift
//  ar-app-scan
//
//  Created by Diego Henrick on 17/11/25.
//

import Foundation

struct ARModelInfo: Identifiable {
    let id: String
    let name: String          // nome bonitinho pra mostrar na UI
    let storagePath: String   // ex: "models/monster.usdz"
    let widthCm: Double
    let heightCm: Double
    let depthCm: Double
}
