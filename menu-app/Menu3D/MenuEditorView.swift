import SwiftUI

/// The restaurant's side: the menu, and the button that hands it to the customer.
struct MenuEditorView: View {
    @Environment(MenuStore.self) private var store
    @State private var editing: Dish?
    @State private var showsCustomer = false
    @State private var showsSettings = false

    var body: some View {
        NavigationStack {
            Group {
                if store.isEmpty {
                    StateView(mood: .happy, title: String(localized: "Your menu, on the table"), text: String(localized: "Add your dishes. Customers see them in 3D, at real size, before ordering.")) {
                        Button("Add first dish") { editing = Dish() }.buttonStyle(PrimaryButton())
                        Button("See an example") { store.fill(with: Samples.dishes, name: Samples.name) }.buttonStyle(SecondaryButton())
                    }
                } else { list }
            }
            .background(Design.Colors.paper).navigationTitle(store.menu.name.isEmpty ? String(localized: "My menu") : store.menu.name)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Settings", systemImage: "gearshape") { showsSettings = true } }
                if !store.isEmpty { ToolbarItem(placement: .topBarTrailing) { Button("Add dish", systemImage: "plus") { editing = Dish(section: store.menu.dishes.last?.section ?? "") } } }
            }
            .sheet(item: $editing) { DishEditor(dish: $0) }
            .sheet(isPresented: $showsSettings) { SettingsView() }
            .fullScreenCover(isPresented: $showsCustomer) { CustomerView() }
            #if DEBUG
            .task { switch Demo.scene { case "editor": editing = store.menu.dishes[0]; case "customer", "dish", "table": showsCustomer = true; case "settings": showsSettings = true; default: break } }
            #endif
        }
    }

    private var list: some View {
        List {
            ForEach(store.menu.sections, id: \.name) { section in
                Section(section.name.isEmpty ? String(localized: "Menu") : section.name) {
                    ForEach(section.dishes) { dish in
                        Button { editing = dish } label: { DishRow(dish: dish, currency: store.menu.currency) }.buttonStyle(.plain)
                            .swipeActions { Button("Delete", systemImage: "trash", role: .destructive) { store.delete(dish) } }
                    }.onMove { store.move(in: section.name, from: $0, to: $1) }
                }.listRowBackground(Design.Colors.card)
            }
        }
        .scrollContentBackground(.hidden)
        .bottomBar { Button { showsCustomer = true } label: { Label("Show to customer", systemImage: "person.2.fill") }.buttonStyle(PrimaryButton()) }
    }
}

struct DishRow: View {
    let dish: Dish
    let currency: String
    var body: some View {
        HStack(spacing: Design.Space.m) {
            DishFace(dish: dish).frame(width: 64, height: 56).clipShape(.rect(cornerRadius: Design.Radius.tile))
            VStack(alignment: .leading, spacing: 2) {
                Text(dish.name).font(.headline).foregroundStyle(Design.Colors.ink)
                if let price = dish.price { Text(price, format: .currency(code: currency)).font(.subheadline).foregroundStyle(Design.Colors.soft) }
            }
            Spacer(minLength: 0)
            if dish.hasModel { Tag3D() }
        }.contentShape(.rect).accessibilityElement(children: .combine)
    }
}

struct Tag3D: View {
    var body: some View {
        HStack(spacing: 4) { Image(systemName: "cube.fill"); Text("3D") }.accessibilityElement(children: .ignore).font(.caption.bold()).foregroundStyle(Design.Colors.primary).padding(.horizontal, 8).padding(.vertical, 4).background(Design.Colors.field, in: .capsule).accessibilityLabel("Has 3D")
    }
}

struct SettingsView: View {
    @Environment(MenuStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var currency = ""
    private let common = ["BRL", "USD", "EUR", "GBP", "MXN", "ARS", "CLP", "COP", "PEN", "UYU", "CAD", "AUD", "JPY", "CHF"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Restaurant") {
                    TextField("Restaurant name", text: $name).submitLabel(.done)
                    Picker("Currency", selection: $currency) { ForEach(common.contains(currency) || currency.isEmpty ? common : [currency] + common, id: \.self) { Text("\($0) · \(Locale.current.localizedString(forCurrencyCode: $0) ?? $0)").tag($0) } }
                }.listRowBackground(Design.Colors.card)
                Section("Lending to customers") { Text("In customer view nothing can be edited. To lock the device to this app, turn on Guided Access in Settings > Accessibility.") }.listRowBackground(Design.Colors.card)
                Section("Privacy") {
                    Text("Your menu, photos and 3D scans stay on this device. There is no account, no ads and no tracking.")
                    Link("Privacy policy", destination: URL(string: "https://github.com/mashiruwu/ar-restaurant-menu/blob/main/menu-app/PRIVACY.md")!)
                }.listRowBackground(Design.Colors.card)
                Section { LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") }.listRowBackground(Design.Colors.card)
            }
            .scrollDismissesKeyboard(.interactively).scrollContentBackground(.hidden).background(Design.Colors.paper).navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .onAppear { name = store.menu.name; currency = store.menu.currency }
            .onChange(of: name) { _, new in if new != store.menu.name { store.rename(new) } }
            .onChange(of: currency) { _, new in if !new.isEmpty, new != store.menu.currency { store.setCurrency(new) } }
        }.fontDesign(.rounded)
    }
}
