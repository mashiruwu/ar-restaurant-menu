import SwiftUI

@main struct Menu3DApp: App {
    @State private var store: MenuStore
    init() {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "demo") {
            let store = MenuStore(folder: .temporaryDirectory.appending(path: "demo-\(UUID().uuidString)"))
            store.setCurrency(Samples.pick("USD", "BRL", "MXN")); 
            var dishes = Samples.dishes
            for i in dishes.indices { dishes[i].id = UUID(uuid: (0, 0, 0, UInt8(i), 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1)) } // Same colours in every photo.
            if let path = UserDefaults.standard.string(forKey: "model"), let name = try? store.keep(URL(filePath: path), as: "usdz") { dishes[0].model = name; dishes[0].sample = nil; dishes[0].heightCm = 24 } // `-model file.usdz` tries a real scan.
            store.fill(with: dishes, name: Samples.name); _store = State(initialValue: store); return
        }
        #endif
        _store = State(initialValue: MenuStore())
    }
    var body: some Scene {
        WindowGroup {
            MenuEditorView().environment(store).fontDesign(.rounded).tint(Design.Colors.primary)
                .alert("Couldn't save", isPresented: .constant(store.saveFailed)) {} message: { Text("This device may be out of space. Free some up and try again.") }
                #if DEBUG
                .task { IconRenderer.renderIfAsked() }
                #endif
        }
    }
}

#if DEBUG
/// `-demo YES -scene editor|customer|dish|table|settings` for photos and checks.
enum Demo { static var scene: String { UserDefaults.standard.bool(forKey: "demo") ? UserDefaults.standard.string(forKey: "scene") ?? "" : "" } }

/// `-renderIcon /path.png` draws the app icon from the app's own art.
@MainActor enum IconRenderer {
    static func renderIfAsked() {
        guard let path = UserDefaults.standard.string(forKey: "renderIcon") else { return }
        let icon = ZStack {
            Color(red: 1, green: 0.95, blue: 0.84)
            Circle().fill(Color(red: 1, green: 0.84, blue: 0.5).opacity(0.6)).frame(width: 830)
            Cloche(mood: .happy, isMoving: false).frame(width: 860, height: 860).offset(y: -20)
        }.frame(width: 1024, height: 1024).clipped().environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: icon); renderer.isOpaque = true
        try? renderer.uiImage?.pngData()?.write(to: URL(filePath: path))
    }
}
#endif
