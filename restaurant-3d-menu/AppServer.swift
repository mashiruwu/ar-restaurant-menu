// AppServer.swift
import Cocoa
import Vapor
import AVFoundation
import RealityKit

final class AppServer {
    private var app: Application!
    private let workDir = FileManager.default.temporaryDirectory.appendingPathComponent("oc_work", isDirectory: true)

    func start(port: Int = 8080) throws {
        try FileManager.default.createDirectory(at: workDir, withIntermediateDirectories: true)

        var env = Environment.production
        try LoggingSystem.bootstrap(from: &env)
        app = Application(env)
        app.http.server.configuration.hostname = "0.0.0.0"
        app.http.server.configuration.port = port

        // POST /upload  (multipart form field "file")
        app.on(.POST, "upload") { req async throws -> Response in
            guard let file = try? req.content.get(File.self, at: "file") else {
                throw Abort(.badRequest, reason: "missing 'file'")
            }
            let jobId = UUID().uuidString
            let jobDir = self.workDir.appendingPathComponent(jobId, isDirectory: true)
            try FileManager.default.createDirectory(at: jobDir, withIntermediateDirectories: true)

            let movURL = jobDir.appendingPathComponent("capture.mov")
            try Data(buffer: file.data).write(to: movURL)

            // Kick processing (non-blocking)
            Task.detached {
                do {
                    let framesDir = jobDir.appendingPathComponent("frames", isDirectory: true)
                    try FileManager.default.createDirectory(at: framesDir, withIntermediateDirectories: true)
                    try Self.extractFrames(from: movURL, to: framesDir, step: 6) // every 6th frame ~5–10 fps
                    try await Self.runObjectCapture(inputFolder: framesDir, outUSDZ: jobDir.appendingPathComponent("result.usdz"))
                    try "ready".write(to: jobDir.appendingPathComponent("status.txt"), atomically: true, encoding: .utf8)
                } catch {
                    try? "error".write(to: jobDir.appendingPathComponent("status.txt"), atomically: true, encoding: .utf8)
                }
            }

            // Return job id
            let res = Response(status: .ok)
            try res.content.encode(["jobId": jobId])
            return res
        }

        // GET /status/:id
        app.get("status", ":id") { req -> [String:String] in
            let id = try req.parameters.require("id")
            let statusURL = self.workDir.appendingPathComponent(id).appendingPathComponent("status.txt")
            let s = (try? String(contentsOf: statusURL)) ?? "processing"
            return ["status": s]
        }

        // GET /model/:id  → result.usdz
        app.get("model", ":id") { req -> Response in
            let id = try req.parameters.require("id")
            let fileURL = self.workDir.appendingPathComponent(id).appendingPathComponent("result.usdz")
            guard FileManager.default.fileExists(atPath: fileURL.path) else { throw Abort(.notFound) }
            var headers = HTTPHeaders()
            headers.add(name: .contentType, value: "model/vnd.usdz+zip")
            headers.add(name: .contentDisposition, value: "attachment; filename=\"scan.usdz\"")
            return Response(status: .ok, headers: headers, body: .init(file: fileURL.path))
        }

        try app.start()
        print("📡 Listening on :\(port)")
    }

    func stop() { app?.shutdown() }

    // ---- Helpers ----
    private static func extractFrames(from movie: URL, to outDir: URL, step: Int) throws {
        let asset = AVAsset(url: movie)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.requestedTimeToleranceBefore = .zero
        gen.requestedTimeToleranceAfter  = .zero
        gen.appliesPreferredTrackTransform = true

        // sample 1 frame every 'step' frames
        let track = try asset.tracks(withMediaType: .video).first ?? { throw NSError() }()
        let fps = track.nominalFrameRate
        let total = Int(CMTimeGetSeconds(asset.duration) * Double(fps))
        var times: [NSValue] = []
        for i in stride(from: 0, to: total, by: step) {
            let t = CMTime(value: CMTimeValue(i), timescale: CMTimeScale(fps))
            times.append(NSValue(time: t))
        }

        var idx = 0
        gen.generateCGImagesAsynchronously(forTimes: times) { _, cg, _, _, _ in
            if let cg = cg {
                let url = outDir.appendingPathComponent(String(format: "frame_%04d.jpg", idx))
                let dst = CGImageDestinationCreateWithURL(url as CFURL, kUTTypeJPEG, 1, nil)!
                CGImageDestinationAddImage(dst, cg, nil)
                CGImageDestinationFinalize(dst)
                idx += 1
            }
        }

        // naive wait until done (good enough for a demo)
        while idx < times.count { RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05)) }
    }

    private static func runObjectCapture(inputFolder: URL, outUSDZ: URL) async throws {
        let session = try PhotogrammetrySession(input: inputFolder, configuration: .init(featureSensitivity: .normal))
        try session.process(requests: [.modelFile(url: outUSDZ, detail: .medium)])
        for await out in session.outputs {
            switch out {
            case .processingComplete: return
            case .requestError(_, let err): throw err
            default: break
            }
        }
    }
}

import Foundation

let server = AppServer()
try server.start(port: 8080)
RunLoop.main.run()  // keep process alive
