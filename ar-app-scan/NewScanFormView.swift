//
//  NewScanFormView.swift
//  ar-app-scan
//
//  Created by Diego Henrick on 16/11/25.
//

import SwiftUI

struct NewScanFormView: View {
    @State private var name: String = ""
    @State private var width: String = ""
    @State private var height: String = ""
    @State private var depth: String = ""

    @State private var goToCamera = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Informações do item") {
                    TextField("Nome (ex: Garrafa Coca 350ml)", text: $name)
                }

                Section("Medidas (em cm)") {
                    TextField("Largura", text: $width)
                        .keyboardType(.decimalPad)
                    TextField("Altura", text: $height)
                        .keyboardType(.decimalPad)
                    TextField("Profundidade", text: $depth)
                        .keyboardType(.decimalPad)
                }

                Section {
                    NavigationLink(
                        destination: CameraCaptureView(
                            itemDraft: makeDraft()
                        ),
                        isActive: $goToCamera
                    ) {
                        EmptyView()
                    }
                    .hidden()

                    Button("Continuar para fotos") {
                        if validate() {
                            goToCamera = true
                        }
                    }
                    .disabled(!canContinue)
                }
            }
            .navigationTitle("Novo item")
        }
    }

    var canContinue: Bool {
        !name.isEmpty && !width.isEmpty && !height.isEmpty && !depth.isEmpty
    }

    func validate() -> Bool {
        Double(width) != nil && Double(height) != nil && Double(depth) != nil
    }

    func makeDraft() -> ScannedItem {
        ScannedItem(
            name: name,
            widthCm: Double(width) ?? 0,
            heightCm: Double(height) ?? 0,
            depthCm: Double(depth) ?? 0,
            photoURLs: []
        )
    }
}
