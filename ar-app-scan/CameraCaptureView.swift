//
//  CameraCaptureView.swift
//  ar-app-scan
//
//  Created by Diego Henrick on 16/11/25.
//
import SwiftUI

struct CameraCaptureView: View {
    @Environment(\.dismiss) var dismiss

    @State var itemDraft: ScannedItem
    @State private var images: [UIImage] = []

    @State private var showCamera = false
    @State private var showLibrary = false

    @State private var isUploading = false
    @State private var uploadStatus: String?

    var body: some View {
        VStack(spacing: 16) {
            Text(itemDraft.name)
                .font(.headline)

            Text("Fotos selecionadas: \(images.count)")
                .foregroundColor(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(Array(images.enumerated()), id: \.offset) { _, img in
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 80, height: 80)
                            .clipped()
                            .cornerRadius(8)
                    }
                }
                .padding(.horizontal)
            }

            Button("Tirar foto (câmera)") {
                showCamera = true
            }
            .buttonStyle(.borderedProminent)

            Button("Escolher da galeria (várias)") {
                showLibrary = true
            }
            .buttonStyle(.bordered)

            Button("Enviar para nuvem") {
                Task { await upload() }
            }
            .buttonStyle(.bordered)
            .disabled(images.isEmpty || isUploading)

            if isUploading {
                ProgressView("Enviando…")
            }

            if let uploadStatus {
                Text(uploadStatus)
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding()
        .navigationTitle("Captura de fotos")
        .sheet(isPresented: $showCamera) {
            ImagePicker(sourceType: .camera) { image in
                if let image {
                    images.append(image)
                }
            }
        }
        .sheet(isPresented: $showLibrary) {
            MultiImagePicker(selectionLimit: 0) { newImages in
                images.append(contentsOf: newImages)
            }
        }
    }

    func upload() async {
        guard !images.isEmpty else { return }
        isUploading = true
        uploadStatus = nil

        do {
            let urls = try await FirebaseUploader.shared.upload(item: itemDraft, images: images)
            var finalItem = itemDraft
            finalItem.photoURLs = urls
            try await FirebaseUploader.shared.saveMetadata(item: finalItem)

            uploadStatus = "✅ Envio concluído!"
            isUploading = false
            // dismiss()
        } catch {
            uploadStatus = "❌ Erro ao enviar: \(error.localizedDescription)"
            isUploading = false
        }
    }
}
