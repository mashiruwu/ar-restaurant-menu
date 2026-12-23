import SwiftUI

/// Tokens: menu paper, a deep green and warm tile colours. Screens use these, never raw values.
enum Design {
    enum Colors {
        static let primary = Color.accentColor
        static let primaryFill = dynamic(0x1E7A5A, 0x1E7A5A)
        static let paper = dynamic(0xFBF8F1, 0x121815)
        static let card = dynamic(0xFFFFFF, 0x1F2824)
        static let field = dynamic(0xECEEE4, 0x2A3530)
        static let ink = dynamic(0x1D2B25, 0xEFF6F1)
        static let soft = dynamic(0x5C6C64, 0xA9BBB1)
        static let line = dynamic(0xDDE2D8, 0x36433D)
        static let gold = dynamic(0xE0A02B, 0xF3C15C)
    }
    enum Tint {
        static let butter = dynamic(0xFFE7AE, 0x33405C)
        static let peach = dynamic(0xFFD5C2, 0x57352A)
        static let mint = dynamic(0xD3EBCD, 0x2F4A30)
        static let sky = dynamic(0xD0E6F2, 0x2A4250)
        static let grape = dynamic(0xE5DAF3, 0x43385A)
        static let all = [butter, peach, mint, sky, grape]
        static func of(_ id: UUID) -> Color { all[Int(id.uuid.3) % all.count] }
    }
    enum Space { static let xs: CGFloat = 4, s: CGFloat = 8, m: CGFloat = 12, l: CGFloat = 16, xl: CGFloat = 20, xxl: CGFloat = 26 }
    enum Radius { static let tile: CGFloat = 14, card: CGFloat = 20 }

    static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { trait in
            let hex = trait.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
        })
    }
}

struct PrimaryButton: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, design: .rounded, weight: .bold)).foregroundStyle(.white)
            .multilineTextAlignment(.center).padding(.vertical, Design.Space.s).frame(maxWidth: .infinity, minHeight: 52).padding(.horizontal, Design.Space.l)
            .background(Design.Colors.primaryFill, in: .capsule)
            .opacity(!isEnabled ? 0.45 : configuration.isPressed ? 0.85 : 1)
            .contentShape(.capsule)
    }
}

struct SecondaryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, design: .rounded, weight: .semibold)).foregroundStyle(Design.Colors.ink)
            .multilineTextAlignment(.center).padding(.vertical, Design.Space.s).frame(maxWidth: .infinity, minHeight: 52).padding(.horizontal, Design.Space.l)
            .background(Design.Colors.field, in: .capsule)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(.capsule)
    }
}

/// A choice that looks the same as the others until it is picked.
struct Chip: View {
    let title: String
    var icon: String?
    var isOn = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.caption.bold()) }
                Text(title)
            }
            .font(.system(.subheadline, design: .rounded, weight: .semibold))
            .foregroundStyle(isOn ? .white : Design.Colors.ink)
            .padding(.horizontal, 14).frame(minHeight: 44)
            .background(isOn ? Design.Colors.primaryFill : Design.Colors.field, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

extension View {
    func card(_ padding: CGFloat = Design.Space.l) -> some View {
        self.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
            .background(Design.Colors.card, in: .rect(cornerRadius: Design.Radius.card))
            .shadow(color: .black.opacity(0.05), radius: 8, y: 3)
    }
    func sectionTitle() -> some View {
        font(.system(.title3, design: .rounded, weight: .bold)).foregroundStyle(Design.Colors.ink).accessibilityAddTraits(.isHeader)
    }
    /// The main action stays above the bottom edge, on the page's own colour.
    func bottomBar(@ViewBuilder _ content: () -> some View) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            content().frame(maxWidth: 520).frame(maxWidth: .infinity).padding(.horizontal, Design.Space.xl).padding(.vertical, Design.Space.m).background(Design.Colors.paper.ignoresSafeArea())
        }
    }
}

/// Lays chips out in as many rows as they need.
struct Flow: Layout {
    var spacing: CGFloat = Design.Space.s
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? rows.map(\.maxX).max() ?? 0, height: rows.map(\.maxY).max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, arrange(subviews, width: bounds.width)) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }
    private func arrange(_ subviews: Subviews, width: CGFloat) -> [CGRect] {
        var x: CGFloat = 0, y: CGFloat = 0, height: CGFloat = 0
        return subviews.map { view in
            let size = view.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if x > 0, x + size.width > width { x = 0; y += height + spacing; height = 0 }
            defer { x += size.width + spacing; height = max(height, size.height) }
            return CGRect(origin: CGPoint(x: x, y: y), size: size)
        }
    }
}
