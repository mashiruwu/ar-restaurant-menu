//
//  ContentView.swift
//  ar-app-scan
//
//  Created by Diego Henrick on 21/10/25.
//
import SwiftUI

struct ContentView: View {

    @State private var showNewScan = false
    @State private var showAR = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Text("AR Menu")
                    .font(.largeTitle.bold())
                    .padding(.top, 32)

                Text("O que você quer fazer?")
                    .font(.headline)
                    .foregroundColor(.secondary)

                Spacer()

                Button {
                    showNewScan = true
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 40, weight: .semibold))
                        Text("Novo scan")
                            .font(.title3.bold())
                        Text("Medir prato/bebida e enviar fotos")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }

                Button {
                    showAR = true
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: "arkit")
                            .font(.system(size: 40, weight: .semibold))
                        Text("Colocar objeto na mesa")
                            .font(.title3.bold())
                        Text("Escolher modelo e ver em AR")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }

                Spacer()
            }
            .padding(.horizontal, 24)
            .sheet(isPresented: $showNewScan) {
                NavigationStack {
                    NewScanFormView()
                }
            }
            .sheet(isPresented: $showAR) {
                ModelPickerView()
            }
        }
    }
}
