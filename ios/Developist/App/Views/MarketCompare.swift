import SwiftUI

/// "How this compares": the first year with us next to the usual alternatives, as simple bars.
struct MarketCompare: View {
    let package: String?
    let setup: Int
    let monthly: Int
    var studio = false

    var body: some View {
        let year = Market.firstYear(package: package, setup: setup, monthly: monthly)
        let scale = Double(max(45_000, year.us))
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: studio ? "What they'll see: how it compares" : "How this compares")
            Text("First year, setup plus 12 months").font(Theme.sans(12)).foregroundStyle(Theme.graphite)
            bar(name: "Your app with us", note: "Designed, built, launched, and looked after", low: year.us, high: nil,
                label: Fmt.money(year.us), scale: scale, us: true)
            ForEach(year.rows) { r in
                bar(name: r.name, note: r.note, low: r.low, high: r.high, label: Market.range(r), scale: scale, us: false)
            }
            Text("Typical published prices for each kind of option, not quotes from specific companies.")
                .font(Theme.sans(11)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    private func bar(name: String, note: String, low: Int, high: Int?, label: String, scale: Double, us: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(name).font(Theme.sans(14, weight: us ? .semibold : .medium))
                Spacer(minLength: 8)
                Text(label).font(Theme.sans(14, weight: us ? .semibold : .regular)).monospacedDigit()
            }
            GeometryReader { geo in
                let w = geo.size.width
                let start = w * min(1, Double(low) / scale)
                let end = high.map { w * min(1, Double($0) / scale) } ?? w
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.hairline.opacity(0.6))
                    if us {
                        Capsule().fill(Theme.ink).frame(width: max(8, start))
                    } else {
                        Capsule().fill(Theme.sand).frame(width: max(8, end - start)).offset(x: start)
                    }
                }
            }
            .frame(height: 6)
            Text(note).font(Theme.sans(11)).foregroundStyle(Theme.graphite)
        }
        .accessibilityElement(children: .combine)
    }
}
