//
//  SheetView.swift
//  ar-app-scan
//
//  Created by Diego Henrick on 21/10/25.
//

import SwiftUI

struct SheetView: View {
    @Binding var isPresented: Bool
    let model: ARModelInfo

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ARViewContainer(
                storagePath: model.storagePath,
                widthCm: model.widthCm,
                heightCm: model.heightCm,
                depthCm: model.depthCm
            )
            .ignoresSafeArea()

            Button {
                isPresented.toggle()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.largeTitle)
                    .foregroundColor(.black)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
            }
            .padding(24)
        }
    }
}
