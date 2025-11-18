//
//  ContentView.swift
//  photogrametry
//
//  Created by Diego Henrick on 21/10/25.
//

import SwiftUI
import RealityKit
import UniformTypeIdentifiers
import FirebaseStorage

struct ContentView: View {
    @State private var isProcessing = false
    @State private var status = "Idle"
    @State private var usdzURL: URL?

    @State private var remoteItems: [RemoteScannedItem] = []
    @State private var selectedItemID: String?

    var body: some View {
        VStack(spacing: 16) {
            Text("📷 Photos → 3D Model").font(.title2)
            Text(status).foregroundColor(.secondary)

            // --- LOCAL PHOTOS (NSOpenPanel) ---
            Button(isProcessing ? "Processing…" : "Import Local Photos") {
                Task { await pickAndProcessLocalPhotos() }
            }
            .disabled(isProcessing)
            .buttonStyle(.borderedProminent)

            Divider().padding(.vertical, 8)

            // --- STORAGE LIST ---
            HStack {
                Text("Itens em scannedItems/ (Storage)")
                    .font(.headline)
                Spacer()
                Button("Atualizar") {
                    Task { await loadRemoteItemsFromStorage() }
                }
                .buttonStyle(.bordered)
            }

            if remoteItems.isEmpty {
                Text("Nenhuma pasta em scannedItems/. Toque em \"Atualizar\".")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            } else {
                List(selection: $selectedItemID) {
                    ForEach(remoteItems) { item in
                        HStack {
                            Text(item.id)
                                .font(.subheadline.bold())
                            Spacer()
                            if selectedItemID == item.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.accentColor)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selectedItemID = item.id
                        }
                    }
                }
                .frame(height: 220)
            }

            Button("Processar fotos do Storage") {
                guard let id = selectedItemID,
                      let item = remoteItems.first(where: { $0.id == id }) else { return }
                Task {
                    await processItemFromStorage(item)
                }
            }
            .disabled(isProcessing || selectedItemID == nil)
            .buttonStyle(.bordered)

            if let url = usdzURL {
                Text("✅ \(url.lastPathComponent)")
                    .font(.footnote)
                    .textSelection(.enabled)
            }
        }
        .frame(width: 480, height: 520)
        .padding()
        .task {
            await loadRemoteItemsFromStorage()
        }
    }

    // MARK: - LOCAL FLOW (NSOpenPanel)

    func pickAndProcessLocalPhotos() async {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.jpeg, .heic, .png]
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }

        isProcessing = true
        status = "Preparing local images…"

        let work = FileManager.default.temporaryDirectory
            .appendingPathComponent("Local-\(UUID().uuidString)", isDirectory: true)

        do {
            try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        } catch {
            status = "❌ \(error.localizedDescription)"
            isProcessing = false
            return
        }

        let input = work.appendingPathComponent("input", isDirectory: true)
        try? FileManager.default.createDirectory(at: input, withIntermediateDirectories: true)

        for (idx, src) in panel.urls.enumerated() {
            let dst = input.appendingPathComponent(
                String(format: "img_%04d.%@", idx, src.pathExtension.lowercased())
            )
            try? FileManager.default.copyItem(at: src, to: dst)
        }

        let outUSDZ = work.appendingPathComponent("object.usdz")
        status = "Running Object Capture (local)…"

        do {
            try await runObjectCapture(inputFolder: input, outUSDZ: outUSDZ)
            status = "✅ Done (local)."
            usdzURL = outUSDZ
            NSWorkspace.shared.activateFileViewerSelecting([outUSDZ])
        } catch {
            status = "❌ Error: \(error.localizedDescription)"
        }

        isProcessing = false
    }

    // MARK: - STORAGE LIST (scannedItems/)

    func loadRemoteItemsFromStorage() async {
        let root = Storage.storage().reference().child("scannedItems")
        await MainActor.run { status = "Listing folders in scannedItems/…" }

        do {
            let folderRefs = try await listFolders(in: root)
            let items = folderRefs.map { ref in
                RemoteScannedItem(id: ref.name, folderRef: ref)
            }

            await MainActor.run {
                self.remoteItems = items
                if selectedItemID == nil {
                    self.selectedItemID = items.first?.id
                }
                self.status = "Found \(items.count) folders in scannedItems/."
            }
        } catch {
            await MainActor.run {
                self.status = "❌ Error listing Storage: \(error.localizedDescription)"
            }
            print("🔥 Storage list error:", error)
        }
    }

    // MARK: - PROCESSAR ITEM DO STORAGE

    func processItemFromStorage(_ item: RemoteScannedItem) async {
        isProcessing = true
        await MainActor.run {
            status = "Downloading photos for \(item.id)…"
        }

        do {
            // Listar os arquivos da pasta (photos)
            let photoRefs = try await listAllFiles(in: item.folderRef)

            let work = FileManager.default.temporaryDirectory
                .appendingPathComponent("Scan-\(item.id)-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)

            let input = work.appendingPathComponent("input", isDirectory: true)
            try FileManager.default.createDirectory(at: input, withIntermediateDirectories: true)

            var index = 0
            for ref in photoRefs {
                let ext = (ref.name as NSString).pathExtension
                let dst = input.appendingPathComponent(
                    String(format: "img_%04d.%@", index, ext.isEmpty ? "jpg" : ext)
                )
                index += 1

                await MainActor.run {
                    status = "Downloading \(ref.name)…"
                }

                try await download(from: ref, to: dst)
            }

            await MainActor.run {
                status = "Running Object Capture (\(item.id))…"
            }

            let outUSDZ = work.appendingPathComponent("\(item.id).usdz")
            try await runObjectCapture(inputFolder: input, outUSDZ: outUSDZ)

            await MainActor.run {
                status = "✅ Model ready. Uploading USDZ…"
                usdzURL = outUSDZ
                NSWorkspace.shared.activateFileViewerSelecting([outUSDZ])
            }

            try await uploadUSDZToStorage(fileURL: outUSDZ, for: item)

            await MainActor.run {
                status = "✅ Finished \(item.id). Model sent to Storage."
            }
        } catch {
            await MainActor.run {
                status = "❌ Error processing item: \(error.localizedDescription)"
            }
            print("🔥 processItemFromStorage error:", error)
        }

        isProcessing = false
    }

    // MARK: - Photogrammetry

    func runObjectCapture(inputFolder: URL, outUSDZ: URL) async throws {
        let session = try PhotogrammetrySession(input: inputFolder, configuration: .init())
        try session.process(requests: [.modelFile(url: outUSDZ, detail: .medium)])
        for try await o in session.outputs {
            switch o {
            case .processingComplete:
                return
            case .requestError(_, let err):
                throw err
            default:
                break
            }
        }
    }

    // MARK: - Storage helpers

    /// Lista subpastas (prefixes) em scannedItems/
    func listFolders(in root: StorageReference) async throws -> [StorageReference] {
        try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<[StorageReference], Error>) in
            root.listAll { result, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: result!.prefixes) // subpastas
                }
            }
        }
    }

    /// Lista arquivos dentro de uma pasta (ignora subpastas)
    func listAllFiles(in folder: StorageReference) async throws -> [StorageReference] {
        try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<[StorageReference], Error>) in
            folder.listAll { result, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: result!.items) // arquivos
                }
            }
        }
    }

    /// Baixa um arquivo do Storage para um caminho local
    func download(from ref: StorageReference, to localURL: URL) async throws {
        try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<Void, Error>) in
            ref.write(toFile: localURL) { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    /// Sobe o USDZ para `models/<id>.usdz` no Storage
    func uploadUSDZToStorage(fileURL: URL, for item: RemoteScannedItem) async throws {
        let storage = Storage.storage()
        let ref = storage.reference()
            .child("models/\(item.id).usdz")

        let data = try Data(contentsOf: fileURL)

        let metadata = StorageMetadata()
        metadata.contentType = "model/vnd.usdz+zip"

        try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<Void, Error>) in
            ref.putData(data, metadata: metadata) { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }

        let url = try await ref.downloadURL()
        print("✅ Uploaded USDZ for \(item.id): \(url)")
    }
}
