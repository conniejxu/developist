import SwiftUI

/// The studio's quote builder, turned around for clients: pick a package and add-ons, see the price.
struct EstimateView: View {
    @Environment(AppState.self) private var state
    @State private var pkgName = "Shop App"
    @State private var features = 0
    @State private var addons: Set<String> = []
    @State private var showRequest = false

    private func applyWelcome() {
        if let plan = state.estimatePlan { pkgName = plan; state.estimatePlan = nil }
        if state.estimateRush { addons.insert("rush"); state.estimateRush = false }
    }

    private var pkg: Catalog.Package { Catalog.package(pkgName) ?? Catalog.packages[0] }
    private var quote: Catalog.Quote { Catalog.quote(pkg, addons: addons, features: features) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    SectionTitle(upright: "Price your", italic: "app", size: 40).padding(.top, 12)
                    Text("A quick estimate. We confirm the final price in writing once we know what you need. No call required.")
                        .font(Theme.sans(15)).foregroundStyle(Theme.graphite)

                    VStack(alignment: .leading, spacing: 10) {
                        Eyebrow(text: "Package")
                        ForEach(Catalog.packages) { p in
                            Button { pkgName = p.name } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(p.name).font(Theme.sans(15, weight: .semibold))
                                        Text(p.timeline).font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                                    }
                                    Spacer()
                                    Image(systemName: pkgName == p.name ? "largecircle.fill.circle" : "circle")
                                }
                                .foregroundStyle(Theme.ink)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if p.id != Catalog.packages.last?.id { Divider().overlay(Theme.hairline) }
                        }
                    }.card()

                    VStack(alignment: .leading, spacing: 12) {
                        Eyebrow(text: "Extras")
                        Stepper(value: $features, in: 0...20) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 0) { Text("Extra features or screens: \(features)").font(Theme.sans(15)); InfoButton(topic: .extras) }
                                Text("from $500 each, depending on size").font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                            }
                        }
                        ForEach(Catalog.addons) { a in
                            Toggle(isOn: Binding(get: { addons.contains(a.id) },
                                                 set: { on in if on { addons.insert(a.id) } else { addons.remove(a.id) } })) {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 0) {
                                        Text(a.label).font(Theme.sans(15))
                                        InfoButton(topic: a.id == "connector" ? .connector : a.id == "rush" ? .rush : .founding)
                                    }
                                    Text(a.note).font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                                }
                            }
                            .disabled(a.id == "connector" && pkg.name == "Custom App")
                        }
                    }.card()

                    VStack(alignment: .leading, spacing: 6) {
                        Eyebrow(text: "Your estimate")
                        HStack(alignment: .firstTextBaseline) {
                            Text((pkg.fromPrice ? "from " : "") + Fmt.money(quote.setup)).font(Theme.serif(40))
                            Text("setup").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                        }
                        HStack(spacing: 0) {
                            Text("+ \(Fmt.money(quote.monthly)) a month after launch").font(Theme.sans(16, weight: .medium))
                            InfoButton(topic: .membership)
                        }
                        Text("\(Fmt.money(quote.setup / 2)) to start, the rest at launch. Usually \(pkg.timeline)\(addons.contains("rush") ? ", faster with rush" : "").")
                            .font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                    }.card()

                    Button("Request this") {
                        state.requestDraftPlan = pkg.name
                        var bits: [String] = []
                        if features > 0 { bits.append("\(features) extra feature\(features == 1 ? "" : "s")") }
                        for a in Catalog.addons where addons.contains(a.id) { bits.append(a.label) }
                        state.requestDraftNote = "Estimate in the app: \(pkg.name), \(Fmt.money(quote.setup)) + \(Fmt.money(quote.monthly))/mo"
                            + (bits.isEmpty ? "" : " (" + bits.joined(separator: ", ") + ")") + "."
                        showRequest = true
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
                .padding(.horizontal, 20).padding(.bottom, 32)
            }
            .linenScreen()
            .sheet(isPresented: $showRequest) { RequestView() }
            .onAppear(perform: applyWelcome)
            .onChange(of: state.estimatePlan) { _, _ in applyWelcome() }
        }
    }
}
