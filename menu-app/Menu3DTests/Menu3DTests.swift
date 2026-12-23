import Foundation
import Testing
@testable import Menu3D

@MainActor @Suite struct MenuStoreTests {
    let folder = URL.temporaryDirectory.appending(path: "menu-test-\(UUID().uuidString)")
    private func exists(_ name: String) -> Bool { FileManager.default.fileExists(atPath: folder.appending(path: name).path()) }

    @Test func savedMenuComesBack() {
        let store = MenuStore(folder: folder); store.rename("Bistro"); store.setCurrency("BRL")
        store.save(Dish(name: "  Soup \n", detail: "Hot", price: Decimal(string: "12.90"), section: " Mains ", sample: "burger"))
        let again = MenuStore(folder: folder)
        #expect(again.menu == store.menu); #expect(again.menu.dishes[0].name == "Soup"); #expect(again.menu.dishes[0].section == "Mains"); #expect(again.menu.dishes[0].price == Decimal(string: "12.90"))
    }
    @Test func unreadableMenuIsKeptAside() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("broken".utf8).write(to: folder.appending(path: "menu.json"))
        let store = MenuStore(folder: folder); #expect(store.isEmpty)
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path()); #expect(files.contains { $0.hasPrefix("menu-unreadable") })
    }
    @Test func replacedAndDeletedDishesLeaveNoFiles() throws {
        let store = MenuStore(folder: folder)
        var dish = Dish(name: "Pie"); dish.photo = try store.keep(Data([1]), as: "jpg"); dish.model = try store.keep(Data([2]), as: "usdz"); store.save(dish)
        let first = dish.photo!; dish.photo = try store.keep(Data([3]), as: "jpg"); store.save(dish)
        #expect(!exists(first)); #expect(exists(dish.photo!)); #expect(exists(dish.model!))
        let picture = dish.model!.replacingOccurrences(of: "usdz", with: "png"); try Data([4]).write(to: folder.appending(path: picture))
        store.delete(dish); #expect(!exists(dish.photo!)); #expect(!exists(dish.model!)); #expect(!exists(picture)); #expect(store.isEmpty)
    }
    @Test func movingStaysInsideItsSection() {
        let store = MenuStore(folder: folder)
        for (name, section) in [("a", "1"), ("x", "2"), ("b", "1"), ("y", "2"), ("c", "1")] { store.save(Dish(name: name, section: section)) }
        store.move(in: "1", from: [0], to: 3); #expect(store.menu.dishes.map(\.name) == ["b", "x", "c", "y", "a"])
        store.move(in: "1", from: [2], to: 0); #expect(store.menu.dishes.map(\.name) == ["a", "x", "b", "y", "c"])
    }
    @Test func sectionsKeepTheirOrder() {
        let menu = Menu(dishes: [Dish(name: "a", section: "Mains"), Dish(name: "b", section: "Drinks"), Dish(name: "c", section: "Mains")])
        #expect(menu.sections.map(\.name) == ["Mains", "Drinks"]); #expect(menu.sections[0].dishes.map(\.name) == ["a", "c"])
    }
    @Test func exampleKeepsTheRestaurantName() {
        let store = MenuStore(folder: folder); store.rename("Mine"); store.fill(with: Samples.dishes, name: "Example")
        #expect(store.menu.name == "Mine"); #expect(store.menu.dishes.count == 4); #expect(!store.menu.dishes.contains { !$0.hasModel })
    }
}

@Suite struct RealSizeTests {
    @Test func askedHeightWins() { #expect(abs(RealSize.scale(height: 1.264, widest: 1.264, heightCm: 24) * 1.264 - 0.24) < 0.0001) }
    @Test func goodFilesAreLeftAlone() { #expect(RealSize.scale(height: 0.09, widest: 0.23, heightCm: nil) == 1) }
    @Test(arguments: [Float(250), 23, 0.0002]) func wrongUnitsStartAtTableSize(widest: Float) { #expect(abs(RealSize.scale(height: widest / 2, widest: widest, heightCm: nil) * widest - 0.25) < 0.001) }
    @Test func emptyModelsDoNotDivideByZero() { #expect(RealSize.scale(height: 0, widest: 0, heightCm: 10) == 1) }
    @Test func heightLimits() { #expect(RealSize.isReasonable(9)); #expect(!RealSize.isReasonable(0)); #expect(!RealSize.isReasonable(400)) }
}
