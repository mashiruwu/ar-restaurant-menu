import RealityKit
import SwiftUI

/// Whether this device can build a 3D dish by itself: iPhone and iPad Pro models with LiDAR.
@MainActor enum Scanner {
    static var isSupported: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        ObjectCaptureSession.isSupported && PhotogrammetrySession.isSupported
        #endif
    }
}

#if targetEnvironment(simulator)
struct ScanView: View { let onDone: (URL) -> Void; var body: some View { EmptyView() } }
#else
/// Walk around the dish, then the device turns the photos into a 3D file. Nothing is uploaded.
struct ScanView: View {
    let onDone: (URL) -> Void
    @State private var session: ObjectCaptureSession?
    @State private var folder = URL.temporaryDirectory.appending(path: "scan-\(UUID().uuidString)")
    @State private var progress: Double?
    @State private var failed = false
    @State private var building: PhotogrammetrySession?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Design.Colors.paper.ignoresSafeArea()
            if failed {
                StateView(mood: .calm, title: String(localized: "The scan didn't work out"), text: String(localized: "Use good light, a plain table and move slowly around the dish.")) { Button("Try again") { begin() }.buttonStyle(PrimaryButton()) }
            } else if let progress {
                StateView(mood: .busy, title: String(localized: "Plating your dish in 3D"), text: String(localized: "Keep the app open. It takes a few minutes.")) { ProgressView(value: progress).tint(Design.Colors.primary) }
            } else if let session {
                ObjectCaptureView(session: session).ignoresSafeArea()
                VStack { Spacer(); controls(session) }.padding(Design.Space.xl)
            }
            VStack { HStack { Spacer(); Button("Cancel") { stop(); dismiss() }.fontWeight(.semibold).padding(.horizontal, Design.Space.l).frame(minHeight: 44).background(.regularMaterial, in: .capsule) }; Spacer() }.padding(Design.Space.l)
        }
        .onAppear { if session == nil { begin() } }
        .onDisappear { stop() }
        .onChange(of: session?.state) { _, state in
            switch state { case .completed: build(); case .failed: failed = true; default: break }
        }
        .interactiveDismissDisabled()
    }

    @ViewBuilder private func controls(_ session: ObjectCaptureSession) -> some View {
        VStack(spacing: Design.Space.m) {
            Text(advice(session)).font(.headline).foregroundStyle(Design.Colors.ink).multilineTextAlignment(.center).padding(Design.Space.m).background(.regularMaterial, in: .rect(cornerRadius: Design.Radius.tile))
            switch session.state {
            case .ready: Button("Find the dish") { if !session.startDetecting() { failed = true } }.buttonStyle(PrimaryButton())
            case .detecting: Button("Start scanning") { session.startCapturing() }.buttonStyle(PrimaryButton())
            case .capturing where session.userCompletedScanPass:
                Button("Make it 3D") { session.finish() }.buttonStyle(PrimaryButton())
                Button("One more lap, a bit higher") { session.beginNewScanPass() }.buttonStyle(SecondaryButton())
            default: EmptyView()
            }
        }
    }

    private func advice(_ session: ObjectCaptureSession) -> String {
        let feedback = session.feedback
        if feedback.contains(.environmentTooDark) || feedback.contains(.environmentLowLight) { return String(localized: "It needs more light") }
        if feedback.contains(.objectTooFar) { return String(localized: "Come a little closer") }
        if feedback.contains(.objectTooClose) { return String(localized: "Step back a little") }
        if feedback.contains(.movingTooFast) { return String(localized: "Slower, please") }
        switch session.state {
        case .ready: return String(localized: "Point at the dish")
        case .detecting: return String(localized: "Fit the whole dish in the box")
        case .capturing: return session.userCompletedScanPass ? String(localized: "Full lap done!") : String(localized: "Walk slowly around the dish")
        default: return String(localized: "One moment…")
        }
    }

    private func begin() {
        stop(); failed = false; progress = nil
        folder = URL.temporaryDirectory.appending(path: "scan-\(UUID().uuidString)")
        let images = folder.appending(path: "images")
        do { try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true) } catch { failed = true; return }
        let new = ObjectCaptureSession(); new.start(imagesDirectory: images); session = new
    }

    private func build() {
        guard progress == nil else { return }
        progress = 0; session = nil
        let images = folder.appending(path: "images"), result = folder.appending(path: "dish.usdz")
        Task {
            do {
                let work = try PhotogrammetrySession(input: images); building = work
                try work.process(requests: [.modelFile(url: result, detail: .reduced)])
                for try await output in work.outputs {
                    switch output {
                    case .requestProgress(_, let fraction): progress = fraction
                    case .requestError(_, let error): throw error
                    case .processingCancelled: return
                    case .processingComplete: onDone(result); dismiss(); return
                    default: break
                    }
                }
            } catch { failed = true; progress = nil }
        }
    }

    private func stop() {
        session?.cancel(); session = nil; building?.cancel(); building = nil
        try? FileManager.default.removeItem(at: folder)
    }
}
#endif
