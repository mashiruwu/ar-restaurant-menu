// App Store images: the mascot and the sample dishes around a photo of the real app.
import AppKit
import SwiftUI

extension Color {
    init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
}

struct Shot {
    let name: String, back: UInt32, dishes: [String], mood: Cloche.Mood
    static let all = [
        Shot(name: "customer", back: 0xFFE7AE, dishes: ["burger", "lemonade"], mood: .happy),
        Shot(name: "dish", back: 0xD3EBCD, dishes: ["sushi", "cake"], mood: .calm),
        Shot(name: "home", back: 0xFFD5C2, dishes: ["cake", "burger"], mood: .happy),
        Shot(name: "editor", back: 0xD0E6F2, dishes: ["lemonade", "sushi"], mood: .calm),
    ]
}

struct Page: View {
    let shot: Shot, lines: [String], screen: NSImage, dishes: [NSImage], isPad: Bool
    private var area: CGSize { isPad ? CGSize(width: 1032, height: 1376) : CGSize(width: 440, height: 956) }
    private var k: CGFloat { isPad ? 1.65 : 1 }
    private var size: CGFloat {
        let base = NSFont.systemFont(ofSize: 100, weight: .black)
        let font = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 100) } ?? base
        return min(44 * k, (area.width - 48 * k) / (lines.map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 1) * 100)
    }
    var body: some View {
        ZStack(alignment: .top) {
            Color(hex: shot.back)
            Circle().fill(.white.opacity(0.35)).frame(width: area.width * 1.25).offset(y: 120 * k)
            VStack(spacing: -2) { ForEach(lines, id: \.self) { Text(verbatim: $0).font(.system(size: size, weight: .black, design: .rounded)).lineLimit(1).fixedSize() } }
                .foregroundStyle(Color(hex: 0x1D2B25)).padding(.top, (isPad ? 34 : 58) * k)
            HStack(alignment: .bottom, spacing: 4) {
                Image(nsImage: dishes[0]).resizable().scaledToFit().frame(width: 116 * k, height: 116 * k)
                Cloche(mood: shot.mood, isMoving: false).frame(width: 150 * k, height: 150 * k)
                Image(nsImage: dishes[1]).resizable().scaledToFit().frame(width: 116 * k, height: 116 * k)
            }.padding(.top, (isPad ? 134 : 166) * k)
            device.offset(y: isPad ? 500 : 336)
        }
        .frame(width: area.width, height: area.height).clipped().environment(\.colorScheme, .light)
    }
    private var device: some View {
        Image(nsImage: screen).resizable().interpolation(.high).aspectRatio(contentMode: .fit).frame(width: isPad ? 760 : 330)
            .clipShape(.rect(cornerRadius: isPad ? 26 : 45, style: .continuous))
            .overlay(alignment: .top) { if !isPad { Capsule().fill(.black).frame(width: 101, height: 30).padding(.top, 11) } }
            .padding(isPad ? 18 : 9).background(Color(hex: 0x1D2B25), in: .rect(cornerRadius: isPad ? 42 : 54, style: .continuous))
            .shadow(color: .black.opacity(0.25), radius: 24, y: 12)
    }
}

@main struct Compose {
    @MainActor static func main() throws {
        let arguments = CommandLine.arguments // content.json, raw dir, out dir, assets
        let all = try JSONDecoder().decode([String: [String: [String]]].self, from: Data(contentsOf: URL(filePath: arguments[1])))
        for device in ["iphone", "ipad"] { for (language, texts) in all { for (index, shot) in Shot.all.enumerated() {
            guard let screen = NSImage(contentsOfFile: "\(arguments[2])/\(device)/\(language)-\(shot.name).png") else { print("missing \(device) \(language) \(shot.name)"); continue }
            let dishes = shot.dishes.compactMap { NSImage(contentsOfFile: "\(arguments[4])/dish-\($0).imageset/\($0).png") }
            let renderer = ImageRenderer(content: Page(shot: shot, lines: texts[shot.name] ?? [], screen: screen, dishes: dishes, isPad: device == "ipad")); renderer.scale = device == "ipad" ? 2 : 3; renderer.isOpaque = true
            let folder = URL(filePath: "\(arguments[3])/\(device)/\(language)"); try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            guard let image = renderer.cgImage, let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
            try png.write(to: folder.appending(path: "\(index + 1)-\(shot.name).png"))
        } } }
    }
}
