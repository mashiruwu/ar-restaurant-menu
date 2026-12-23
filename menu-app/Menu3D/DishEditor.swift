import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// One dish: text, photo and its 3D file.
struct DishEditor: View {
    @State private var dish: Dish
    private let original: Dish
    @State private var photo: PhotosPickerItem?
    @State private var picksFile = false
    @State private var scans = false
    @State private var isBusy = false
    @State private var problem: String?
    @State private var asksToDelete = false
    @State private var asksToDiscard = false
    /// Files added in this visit; the unused ones go away at the end.
    @State private var added: [String] = []
    @Environment(MenuStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    init(dish: Dish) { _dish = State(initialValue: dish); original = dish }
    private var isNew: Bool { !store.menu.dishes.contains { $0.id == dish.id } }
    private var sections: [String] { store.menu.sections.map(\.name).filter { !$0.isEmpty && $0 != dish.section } }

    var body: some View {
        NavigationStack {
            Form {
                Section { face.listRowInsets(EdgeInsets()) }
                Section {
                    TextField("Dish name", text: $dish.name).font(.headline)
                    TextField("What's in it", text: $dish.detail, axis: .vertical).lineLimit(2...5)
                    HStack { Text("Price"); TextField("Price", value: $dish.price, format: .currency(code: store.menu.currency), prompt: Text(verbatim: "0")).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                }.listRowBackground(Design.Colors.card)
                Section("Section") {
                    TextField("Mains, desserts, drinks…", text: $dish.section)
                    if !sections.isEmpty { ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(sections, id: \.self) { name in Chip(title: name) { dish.section = name } } } } }
                }.listRowBackground(Design.Colors.card)
                Section {
                    if Scanner.isSupported { Button { scans = true } label: { Label(dish.hasModel ? "Scan again" : "Scan the dish", systemImage: "camera.viewfinder") } }
                    Button { picksFile = true } label: { Label("Use a USDZ file", systemImage: "doc.badge.plus") }
                    if dish.hasModel {
                        HStack { Text("Real height"); TextField("Real height", value: $dish.heightCm, format: .number.precision(.fractionLength(0...1)), prompt: Text("automatic")).keyboardType(.decimalPad).multilineTextAlignment(.trailing); Text(verbatim: "cm").foregroundStyle(Design.Colors.soft) }
                        Button("Remove 3D", systemImage: "trash", role: .destructive) { dish.model = nil; dish.sample = nil; dish.heightCm = nil }
                    }
                } header: { Text("In 3D") } footer: { if !Scanner.isSupported { Text("Scanning needs an iPhone or iPad Pro with LiDAR. Here you can use a 3D file made on another device.") } }
                .listRowBackground(Design.Colors.card)
                if !isNew { Section { Button("Delete dish", role: .destructive) { asksToDelete = true } }.listRowBackground(Design.Colors.card) }
            }
            .scrollDismissesKeyboard(.interactively).scrollContentBackground(.hidden).background(Design.Colors.paper)
            .navigationTitle(isNew ? "New dish" : "Edit dish").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { if dish == original { close() } else { asksToDiscard = true } } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(dish.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isBusy) }
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Hide keyboard", systemImage: "keyboard.chevron.compact.down") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) } }
            }
            .interactiveDismissDisabled(dish != original)
            .confirmationDialog("Discard your changes?", isPresented: $asksToDiscard, titleVisibility: .visible) { Button("Discard", role: .destructive) { close() } }
            .confirmationDialog("Delete this dish?", isPresented: $asksToDelete, titleVisibility: .visible) { Button("Delete", role: .destructive) { store.delete(original); close() } } message: { Text("Its photo and 3D file go too.") }
            .fileImporter(isPresented: $picksFile, allowedContentTypes: [.usdz]) { result in if case .success(let url) = result { Task { await use(url) } } }
            .fullScreenCover(isPresented: $scans) { ScanView { url in Task { await use(url) } } }
            .alert(problem ?? "", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {}
            .onChange(of: photo) { _, item in Task { await use(item) } }
            .onDisappear(perform: tidy)
        }.fontDesign(.rounded)
    }

    private var face: some View {
        ZStack(alignment: .bottomTrailing) {
            DishFace(dish: dish).frame(height: 190).frame(maxWidth: .infinity)
            if isBusy { ProgressView().controlSize(.large).frame(maxWidth: .infinity, maxHeight: .infinity).background(.ultraThinMaterial) }
            HStack {
                if dish.photo != nil { Button("Remove photo", systemImage: "trash") { dish.photo = nil }.labelStyle(.iconOnly).frame(width: 44, height: 44).background(.regularMaterial, in: .circle) }
                PhotosPicker(selection: $photo, matching: .images) { Label(dish.photo == nil ? "Add photo" : "Change photo", systemImage: "photo").font(.subheadline.bold()).padding(.horizontal, Design.Space.l).frame(minHeight: 44).background(.regularMaterial, in: .capsule) }
            }.buttonStyle(.plain).padding(Design.Space.m)
        }
    }

    private func use(_ url: URL) async {
        isBusy = true; defer { isBusy = false }
        let isOpen = url.startAccessingSecurityScopedResource(); defer { if isOpen { url.stopAccessingSecurityScopedResource() } }
        guard let name = try? store.keep(url, as: "usdz") else { problem = String(localized: "This file couldn't be copied. The device may be out of space."); return }
        added.append(name)
        guard let copy = store.url(name), await DishModel.heightCm(copy) != nil else { problem = String(localized: "This 3D file couldn't be opened"); return }
        dish.model = name; dish.sample = nil; dish.heightCm = nil
    }
    private func use(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        isBusy = true; defer { isBusy = false; photo = nil }
        guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data), let small = await image.byPreparingThumbnail(ofSize: fit(image.size, in: 1400))?.jpegData(compressionQuality: 0.85), let name = try? store.keep(small, as: "jpg")
        else { problem = String(localized: "This photo couldn't be opened. Try another one."); return }
        added.append(name); dish.photo = name
    }
    private func fit(_ size: CGSize, in side: CGFloat) -> CGSize { let k = min(1, side / max(size.width, size.height, 1)); return CGSize(width: size.width * k, height: size.height * k) }

    private func save() {
        if let cm = dish.heightCm, !RealSize.isReasonable(cm) { problem = String(localized: "The height must be between 1 and 150 cm."); return }
        store.save(dish); if !store.saveFailed { close() }
    }
    private func close() { dismiss() }
    private func tidy() {
        guard !scans, !picksFile else { return }
        let kept = store.menu.dishes.first { $0.id == dish.id }
        for name in added where name != kept?.photo && name != kept?.model { store.remove(name) }
    }
}
