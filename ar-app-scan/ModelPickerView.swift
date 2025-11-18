//
//  ModelPickerView.swift
//  ar-app-scan
//
//  Created by Diego Henrick on 17/11/25.
//

import SwiftUI

struct ModelPickerView: View {
    @Environment(\.dismiss) private var dismiss

    @StateObject private var viewModel = ARModelsViewModel()

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isLoading && viewModel.models.isEmpty {
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Carregando modelos do Firebase…")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                } else if let error = viewModel.errorMessage, viewModel.models.isEmpty {
                    VStack(spacing: 12) {
                        Text("❌ Erro ao carregar")
                            .font(.headline)
                        Text(error)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                        Button("Tentar novamente") {
                            Task { await viewModel.load() }
                        }
                    }
                    .padding()
                } else if viewModel.models.isEmpty {
                    Text("Nenhum modelo cadastrado ainda.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                } else {
                    List(viewModel.models) { model in
                        NavigationLink {
                            ARModelView(model: model)
                                .ignoresSafeArea(edges: .bottom)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(model.name)
                                    .font(.headline)
                                Text(model.storagePath)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Escolha o modelo")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fechar") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    if !viewModel.isLoading {
                        Button {
                            Task { await viewModel.load() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                    }
                }
            }
            .task {
                await viewModel.load()
            }
        }
    }
}
