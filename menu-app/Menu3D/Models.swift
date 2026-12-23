import Foundation
import Observation

struct Dish: Codable, Identifiable, Hashable {
    var id = UUID()
    var name = ""
    var detail = ""
    var price: Decimal?
    var section = ""
    /// Files in the menu's folder.
    var photo: String?
    var model: String?
    /// One of the dishes that come with the app.
    var sample: String?
    /// Real height in centimetres, when the 3D file's own size is wrong.
    var heightCm: Double?

    var hasModel: Bool { model != nil || sample != nil }
}

struct Menu: Codable, Equatable {
    var name = ""
    var currency = Locale.current.currency?.identifier ?? "USD"
    var dishes: [Dish] = []

    /// Sections in the order their first dish appears.
    var sections: [(name: String, dishes: [Dish])] {
        var order: [String] = []
        for dish in dishes where !order.contains(dish.section) { order.append(dish.section) }
        return order.map { name in (name, dishes.filter { $0.section == name }) }
    }
}

/// The restaurant's menu, saved on this device: one JSON file, photos and 3D files beside it.
@MainActor @Observable final class MenuStore {
    private(set) var menu = Menu()
    private(set) var saveFailed = false
    let folder: URL
    private var file: URL { folder.appending(path: "menu.json") }

    init(folder: URL = .applicationSupportDirectory.appending(path: "menu")) {
        self.folder = folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard let data = try? Data(contentsOf: file) else { return }
        if let saved = try? JSONDecoder().decode(Menu.self, from: data) { menu = saved }
        else { try? FileManager.default.moveItem(at: file, to: folder.appending(path: "menu-unreadable-\(Int(Date.now.timeIntervalSince1970)).json")) }
    }

    var isEmpty: Bool { menu.dishes.isEmpty }

    func rename(_ name: String) { menu.name = String(name.prefix(60)); save() }
    func setCurrency(_ code: String) { menu.currency = code; save() }

    func save(_ dish: Dish) {
        var dish = dish
        dish.name = dish.name.trimmingCharacters(in: .whitespacesAndNewlines)
        dish.section = dish.section.trimmingCharacters(in: .whitespacesAndNewlines)
        if let index = menu.dishes.firstIndex(where: { $0.id == dish.id }) {
            let old = menu.dishes[index]
            menu.dishes[index] = dish; save()
            if !saveFailed { for name in [old.photo, old.model].compactMap({ $0 }) where name != dish.photo && name != dish.model { remove(name) } }
        } else { menu.dishes.append(dish); save() }
    }
    func delete(_ dish: Dish) {
        menu.dishes.removeAll { $0.id == dish.id }; save()
        if !saveFailed { [dish.photo, dish.model].compactMap { $0 }.forEach(remove) }
    }
    /// Moves dishes inside one section and leaves the others where they are.
    func move(in section: String, from: IndexSet, to: Int) {
        let places = menu.dishes.indices.filter { menu.dishes[$0].section == section }
        let moving = from.sorted().map { menu.dishes[places[$0]] }
        var items = places.map { menu.dishes[$0] }
        for index in from.sorted(by: >) { items.remove(at: index) }
        items.insert(contentsOf: moving, at: to - from.filter { $0 < to }.count)
        for (place, dish) in zip(places, items) { menu.dishes[place] = dish }
        save()
    }
    func fill(with samples: [Dish], name: String) { if menu.name.isEmpty { menu.name = name }; menu.dishes += samples; save() }

    func url(_ name: String?) -> URL? { name.map { folder.appending(path: $0) } }
    func modelURL(_ dish: Dish) -> URL? { url(dish.model) ?? dish.sample.flatMap { Bundle.main.url(forResource: $0, withExtension: "usdz") } }

    /// Copies a file into the menu and returns its new name.
    func keep(_ source: URL, as type: String) throws -> String {
        let name = "\(UUID().uuidString).\(type)"
        try FileManager.default.copyItem(at: source, to: folder.appending(path: name)); return name
    }
    func keep(_ data: Data, as type: String) throws -> String {
        let name = "\(UUID().uuidString).\(type)"
        try data.write(to: folder.appending(path: name), options: .atomic); return name
    }
    func remove(_ name: String) {
        let url = folder.appending(path: name); try? FileManager.default.removeItem(at: url)
        if url.pathExtension == "usdz" { try? FileManager.default.removeItem(at: url.deletingPathExtension().appendingPathExtension("png")) }
    }

    private func save() {
        do { try JSONEncoder().encode(menu).write(to: file, options: .atomic); saveFailed = false } catch { saveFailed = true }
    }
}

/// How much to scale a model so it stands at its real size on the table.
enum RealSize {
    static func scale(height: Float, widest: Float, heightCm: Double?) -> Float {
        guard height > 0, widest > 0 else { return 1 }
        if let heightCm, heightCm > 0 { return Float(heightCm / 100) / height }
        return (0.01...2).contains(widest) ? 1 : 0.25 / widest // No dish is that big or small: start at 25 cm, the owner can correct the height.
    }
    static func isReasonable(_ cm: Double) -> Bool { (1...150).contains(cm) }
}

enum Samples {
    static var language: String { String((Bundle.main.preferredLocalizations.first ?? "en").prefix(2)) }
    static func pick(_ en: String, _ pt: String, _ es: String) -> String { ["pt": pt, "es": es][language] ?? en }
    static var name: String { pick("Corner Bistro", "Bistrô da Esquina", "Bistró de la Esquina") }
    static var dishes: [Dish] {
        let mains = pick("Mains", "Pratos", "Platos"), sweet = pick("Desserts", "Sobremesas", "Postres"), drinks = pick("Drinks", "Bebidas", "Bebidas")
        return [
            Dish(name: pick("House burger", "Hambúrguer da casa", "Hamburguesa de la casa"), detail: pick("Beef patty, cheese, tomato and fries on the side.", "Carne, queijo, tomate e batata frita ao lado.", "Carne, queso, tomate y papas al lado."), price: 32, section: mains, sample: "burger"),
            Dish(name: pick("Salmon board", "Tábua de salmão", "Tabla de salmón"), detail: pick("Three nigiri, five rolls, ginger and wasabi.", "Três niguiris, cinco rolos, gengibre e wasabi.", "Tres niguiris, cinco rollos, jengibre y wasabi."), price: 48, section: mains, sample: "sushi"),
            Dish(name: pick("Carrot cake", "Bolo de cenoura", "Pastel de zanahoria"), detail: pick("Three layers with chocolate and a cherry.", "Três camadas com chocolate e cereja.", "Tres capas con chocolate y cereza."), price: 18, section: sweet, sample: "cake"),
            Dish(name: pick("Mint lemonade", "Limonada com hortelã", "Limonada con menta"), detail: pick("Tall glass, ice and a slice of lemon.", "Copo alto, gelo e uma rodela de limão.", "Vaso alto, hielo y una rodaja de limón."), price: 14, section: drinks, sample: "lemonade"),
        ]
    }
}
