import SwiftUI

/// What the customer holds: only looking, nothing to edit.
struct CustomerView: View {
    @Environment(MenuStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var path: [Dish] = []
    @State private var asksToLeave = false
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: Design.Space.xxl) {
                    ForEach(store.menu.sections, id: \.name) { section in
                        VStack(alignment: .leading, spacing: Design.Space.m) {
                            if !section.name.isEmpty { Text(section.name).sectionTitle() }
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: width == .regular ? 380 : 260), spacing: Design.Space.m, alignment: .top)], spacing: Design.Space.m) {
                                ForEach(section.dishes) { dish in Button { path = [dish] } label: { DishCard(dish: dish, currency: store.menu.currency) }.buttonStyle(.plain) }
                            }
                        }
                    }
                }.padding(Design.Space.xl)
            }
            .background(Design.Colors.paper).navigationTitle(store.menu.name.isEmpty ? String(localized: "Menu") : store.menu.name)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Staff only", systemImage: "lock.fill") { asksToLeave = true }.tint(Design.Colors.soft) } }
            .navigationDestination(for: Dish.self) { DishPage(dish: $0) }
            .confirmationDialog("Back to editing the menu?", isPresented: $asksToLeave, titleVisibility: .visible) { Button("I work here") { dismiss() } }
        }
        .fontDesign(.rounded)
        #if DEBUG
        .task { if ["dish", "table"].contains(Demo.scene) { let i = UserDefaults.standard.integer(forKey: "dish"); path = [store.menu.dishes[i]] } }
        #endif
    }
}

private struct DishCard: View {
    let dish: Dish
    let currency: String
    @Environment(\.horizontalSizeClass) private var width
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DishFace(dish: dish).frame(height: width == .regular ? 240 : 150).frame(maxWidth: .infinity).overlay(alignment: .topTrailing) { if dish.hasModel { Tag3D().padding(Design.Space.s) } }
            HStack(alignment: .firstTextBaseline) {
                Text(dish.name).font(.headline).foregroundStyle(Design.Colors.ink)
                Spacer()
                if let price = dish.price { Text(price, format: .currency(code: currency)).font(.headline).foregroundStyle(Design.Colors.primary) }
            }.padding(Design.Space.m)
        }
        .background(Design.Colors.card).clipShape(.rect(cornerRadius: Design.Radius.card)).shadow(color: .black.opacity(0.05), radius: 8, y: 3).contentShape(.rect).accessibilityElement(children: .combine)
    }
}

/// One dish, turning in 3D, and the way to the table.
struct DishPage: View {
    let dish: Dish
    @Environment(MenuStore.self) private var store
    @State private var isReady = false
    @State private var showsTable = false
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Design.Space.l) {
                ZStack {
                    if !isReady { DishFace(dish: dish) } else { Design.Tint.of(dish.id) }
                    if let url = store.modelURL(dish) { SpinView(url: url, heightCm: dish.heightCm) { ready in withAnimation(.easeOut(duration: 0.24)) { isReady = ready } }.opacity(isReady ? 1 : 0) }
                }
                .frame(height: width == .regular ? 560 : 330).clipShape(.rect(cornerRadius: 28)).accessibilityElement().accessibilityLabel(dish.hasModel ? Text("\(dish.name) in 3D") : Text(dish.name))
                HStack(alignment: .firstTextBaseline) {
                    Text(dish.name).font(.title.bold()).foregroundStyle(Design.Colors.ink)
                    Spacer()
                    if let price = dish.price { Text(price, format: .currency(code: store.menu.currency)).font(.title2.bold()).foregroundStyle(Design.Colors.primary) }
                }
                if !dish.detail.isEmpty { Text(dish.detail).font(.body).foregroundStyle(Design.Colors.soft) }
            }.padding(Design.Space.xl).frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize).background(Design.Colors.paper).navigationBarTitleDisplayMode(.inline)
        .bottomBar { if dish.hasModel, TableView.isSupported || isDemo { Button { showsTable = true } label: { Label("See it on the table", systemImage: "arkit") }.buttonStyle(PrimaryButton()) } }
        .fullScreenCover(isPresented: $showsTable) { TableView(dishes: store.menu.dishes, first: dish) }
        #if DEBUG
        .task { if Demo.scene == "table" { try? await Task.sleep(for: .seconds(1)); showsTable = true } }
        #endif
    }
    private var isDemo: Bool {
        #if DEBUG
        !Demo.scene.isEmpty
        #else
        false
        #endif
    }
}
