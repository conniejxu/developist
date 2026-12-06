import SwiftUI

/// The Developist look: linen and ink with Instrument Serif headlines that end in italic, Inter for the rest.
enum Theme {
    static let linen = Color(hex: 0xF4F0E8)
    static let card = Color(hex: 0xFBF9F4)
    static let sand = Color(hex: 0xD8D0C4)
    static let hairline = Color(hex: 0xE2DACD)
    static let ink = Color(hex: 0x0B0B0B)
    static let graphite = Color(hex: 0x6E675E)
    static let moss = Color(hex: 0x4E6B52)
    static let clay = Color(hex: 0xA4503A)

    static func serif(_ size: CGFloat, italic: Bool = false) -> Font {
        .custom(italic ? "InstrumentSerif-Italic" : "InstrumentSerif-Regular", size: size,
                relativeTo: size > 24 ? .largeTitle : .title3)
    }

    static func sans(_ size: CGFloat, weight: SansWeight = .regular) -> Font {
        .custom(weight.rawValue, size: size, relativeTo: size >= 17 ? .body : (size >= 14 ? .subheadline : .caption))
    }

    enum SansWeight: String {
        case regular = "Inter-Regular", medium = "Inter-Medium", semibold = "Inter-SemiBold"
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}

extension String {
    /// Keeps the last two words together so no line ends with one word on its own.
    var unstraggled: String {
        guard let r = range(of: " ", options: .backwards), r.upperBound < endIndex else { return self }
        return replacingCharacters(in: r, with: " \u{2060}")
    }
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// "Your *project*": an upright start and an italic ending.
struct SectionTitle: View {
    var upright: String
    var italic: String
    var size: CGFloat = 32
    var color: Color = Theme.ink

    var body: some View {
        (Text(upright.isEmpty ? "" : upright + " ").font(Theme.serif(size))
         + Text(italic.unstraggled).font(Theme.serif(size, italic: true)))
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct Eyebrow: View {
    var text: String
    var body: some View {
        Text(text.uppercased())
            .font(Theme.sans(11, weight: .semibold))
            .tracking(1.2)
            .foregroundStyle(Theme.graphite)
    }
}

struct Pill: View {
    var text: String
    var symbol: String? = nil
    var selected: Bool = false

    var body: some View {
        HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol).font(.system(size: 11, weight: .semibold)) }
            Text(text).font(Theme.sans(13, weight: .medium))
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(selected ? Theme.ink : Theme.card, in: Capsule())
        .foregroundStyle(selected ? Theme.linen : Theme.ink)
        .overlay(Capsule().stroke(selected ? Color.clear : Theme.hairline, lineWidth: 1))
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = Brand.accent
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.sans(15, weight: .semibold))
            .foregroundStyle(Theme.linen)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(color.opacity(configuration.isPressed ? 0.85 : 1), in: Capsule())
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.sans(15, weight: .semibold))
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(Theme.card.opacity(configuration.isPressed ? 0.7 : 1), in: Capsule())
            .overlay(Capsule().stroke(Theme.ink.opacity(0.35), lineWidth: 1))
    }
}

/// Lets one button switch between button styles.
struct AnyButtonStyle: ButtonStyle {
    private let make: (Configuration) -> AnyView
    init<S: ButtonStyle>(_ style: S) { make = { AnyView(style.makeBody(configuration: $0)) } }
    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}

struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
    }
}

extension View {
    func card() -> some View { modifier(CardBackground()) }

    func linenScreen() -> some View {
        self.scrollContentBackground(.hidden)
            .background(Theme.linen.ignoresSafeArea())
            // When content scrolls under the top bar, give the bar a linen backing so nothing shows through.
            .toolbarBackground(Theme.linen, for: .navigationBar)
    }
}

/// Text field with the family look.
struct Field: View {
    var label: String
    @Binding var text: String
    var prompt: String = ""
    var axis: Axis = .horizontal
    var keyboard: UIKeyboardType = .default

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(Theme.sans(13, weight: .medium)).foregroundStyle(Theme.graphite)
            TextField(prompt, text: $text, axis: axis)
                .font(Theme.sans(16))
                .keyboardType(keyboard)
                .lineLimit(axis == .vertical ? 4...10 : 1...1)
                .padding(12)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
        }
    }
}

/// A row of choices that wraps onto new lines.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > width, x > 0 { x = 0; y += rowH + spacing; rowH = 0 }
            x += s.width + spacing; rowH = max(rowH, s.height)
        }
        return CGSize(width: width == .infinity ? x : width, height: y + rowH)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += rowH + spacing; rowH = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing; rowH = max(rowH, s.height)
        }
    }
}

enum Fmt {
    static func money(_ v: Int?) -> String {
        let f = NumberFormatter(); f.numberStyle = .currency; f.currencyCode = "USD"; f.maximumFractionDigits = 0
        return f.string(from: NSNumber(value: v ?? 0)) ?? "$\(v ?? 0)"
    }
    static func day(_ d: Date?) -> String {
        guard let d else { return "" }
        return d.formatted(.dateTime.month(.abbreviated).day().year())
    }
    static func ago(_ d: Date?) -> String {
        guard let d else { return "" }
        return d.formatted(.relative(presentation: .named))
    }
}
