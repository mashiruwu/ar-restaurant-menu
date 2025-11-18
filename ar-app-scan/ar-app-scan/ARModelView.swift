//
//  ARModelView.swift
//  ar-app-scan
//
//  Created by Diego Henrick on 17/11/25.
//

import SwiftUI

struct ARModelView: View {
    let model: ARModelInfo

    var body: some View {
        ZStack {
            ARViewContainer(
                storagePath: model.storagePath,
                widthCm: model.widthCm,
                heightCm: model.heightCm,
                depthCm: model.depthCm
            )
            .ignoresSafeArea()
        }
        .navigationTitle(model.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
