import SwiftUI

/// The mascot: a serving dome that peeks. Drawn in code, no image files.
struct Cloche: View {
    enum Mood { case calm, happy, busy }
    var mood = Mood.calm
    var isMoving = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || !isMoving)) { timeline in
            let time = reduceMotion || !isMoving ? 0.6 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let unit = min(size.width, size.height) / 100
                context.translateBy(x: (size.width - 100 * unit) / 2, y: (size.height - 100 * unit) / 2); context.scaleBy(x: unit, y: unit)
                draw(&context, time: time)
            }
        }.aspectRatio(1, contentMode: .fit).accessibilityHidden(true)
    }

    private func draw(_ context: inout GraphicsContext, time: Double) {
        func color(_ hex: UInt32, _ a: Double = 1) -> GraphicsContext.Shading { .color(Color(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255).opacity(a)) }
        func oval(_ c: GraphicsContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ hex: UInt32, _ a: Double = 1) { c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)), with: color(hex, a)) }
        oval(context, 8, 84, 84, 9, 0x1D2B25, 0.12)
        context.fill(Path(roundedRect: CGRect(x: 5, y: 76, width: 90, height: 9), cornerRadius: 4.5), with: color(0xE0A02B))
        context.fill(Path(roundedRect: CGRect(x: 5, y: 76, width: 90, height: 4), cornerRadius: 2), with: color(0xF6C764))
        var dome = context
        if mood != .calm { // The lid lifts; steam comes out while it works.
            for (i, x) in (mood == .busy ? [9.0, 17] : []).enumerated() {
                var steam = Path(); let sway = sin(time * 2 + Double(i)) * 2
                steam.move(to: CGPoint(x: x, y: 58)); steam.addCurve(to: CGPoint(x: x - 3 + sway, y: 32), control1: CGPoint(x: x - 9, y: 50), control2: CGPoint(x: x + 6, y: 41))
                context.stroke(steam, with: color(0xA9BBB1, 0.7), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
            let lift = mood == .busy ? 9 + sin(time * 3) * 3 : 10
            dome.translateBy(x: 88, y: 76); dome.rotate(by: .degrees(lift)); dome.translateBy(x: -88, y: -76)
        }
        var lid = Path(); lid.move(to: CGPoint(x: 12, y: 76)); lid.addCurve(to: CGPoint(x: 50, y: 28), control1: CGPoint(x: 12, y: 46), control2: CGPoint(x: 28, y: 28)); lid.addCurve(to: CGPoint(x: 88, y: 76), control1: CGPoint(x: 72, y: 28), control2: CGPoint(x: 88, y: 46)); lid.closeSubpath()
        oval(dome, 44, 17, 12, 12, 0xE0A02B); dome.fill(lid, with: color(0x2A9A72))
        dome.fill(Path(roundedRect: CGRect(x: 10, y: 70, width: 80, height: 7), cornerRadius: 3.5), with: color(0x1E7A5A))
        var shine = Path(); shine.move(to: CGPoint(x: 23, y: 58)); shine.addQuadCurve(to: CGPoint(x: 38, y: 37), control: CGPoint(x: 26, y: 44)); dome.stroke(shine, with: color(0xFFFFFF, 0.4), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        if mood == .happy {
            var eyes = Path(); for x in [41.0, 61] { eyes.move(to: CGPoint(x: x - 5, y: 54)); eyes.addQuadCurve(to: CGPoint(x: x + 5, y: 54), control: CGPoint(x: x, y: 45)) }
            dome.stroke(eyes, with: color(0x12241D), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
        } else { for x in [41.0, 61] { oval(dome, x - 3.5, 47, 7, 9, 0x12241D); oval(dome, x - 0.5, 48.5, 2.8, 2.8, 0xFFFFFF) } }
        var mouth = Path(); mouth.move(to: CGPoint(x: 45.5, y: 60)); mouth.addQuadCurve(to: CGPoint(x: 56.5, y: 60), control: CGPoint(x: 51, y: mood == .happy ? 69 : 65))
        dome.stroke(mouth, with: color(0x12241D), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
        oval(dome, 30, 57, 7, 4.5, 0xFFFFFF, 0.28); oval(dome, 66, 57, 7, 4.5, 0xFFFFFF, 0.28)
    }
}

/// A full-page message with the mascot and one action.
struct StateView<Actions: View>: View {
    var mood = Cloche.Mood.calm
    let title: String
    let text: String
    @ViewBuilder var actions: Actions
    var body: some View {
        VStack(spacing: Design.Space.l) {
            Spacer()
            Cloche(mood: mood).frame(width: 180)
            Text(title).font(.title2.bold()).foregroundStyle(Design.Colors.ink).multilineTextAlignment(.center)
            Text(text).foregroundStyle(Design.Colors.soft).multilineTextAlignment(.center)
            VStack(spacing: Design.Space.s) { actions }.padding(.top, Design.Space.s)
            Spacer()
        }.padding(.horizontal, Design.Space.xxl).frame(maxWidth: 480).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// A dish in the menu: its photo, a picture of its 3D file, or the mascot's plate.
struct DishFace: View {
    let dish: Dish
    @Environment(MenuStore.self) private var store
    @State private var image: UIImage?
    var body: some View {
        ZStack {
            Design.Tint.of(dish.id)
            if let image { Image(uiImage: image).resizable().aspectRatio(contentMode: dish.photo != nil ? .fill : .fit).padding(dish.photo == nil ? 6 : 0) }
            else { Image(systemName: "fork.knife").font(.title).foregroundStyle(Design.Colors.soft.opacity(0.6)) }
        }
        .clipped().accessibilityHidden(true)
        .task(id: "\(dish.photo ?? "")\(dish.model ?? "")\(dish.sample ?? "")") { image = await load() }
    }
    private func load() async -> UIImage? {
        if let photo = store.url(dish.photo) { return await Task.detached { UIImage(contentsOfFile: photo.path()) ?? (try? Data(contentsOf: photo)).flatMap(UIImage.init) }.value }
        if dish.model != nil, let url = store.modelURL(dish) {
            let picture = url.deletingPathExtension().appendingPathExtension("png") // Kept beside the 3D file.
            if let saved = UIImage(contentsOfFile: picture.path()) { return saved }
            guard let data = await DishModel.picture(of: url) else { return nil }
            try? data.write(to: picture); return UIImage(data: data)
        }
        return dish.sample.flatMap { UIImage(named: "dish-\($0)") }
    }
}
