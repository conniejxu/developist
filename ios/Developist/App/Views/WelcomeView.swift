import SwiftUI

/// First open: four quick questions, then a suggested package with its price. Skippable, shown once.
struct WelcomeView: View {
    @Environment(AppState.self) private var state
    @State private var step = Demo.screen == "talk" ? 3 : 0
    @State private var business: String?
    @State private var wants: Set<String> = []
    @State private var timing: String?
    @State private var talk: String?
    @State private var forward = true

    private let businesses = [
        ("shopify", "An online shop on Shopify"),
        ("service", "A studio, salon, or service business"),
        ("food", "A café, bakery, or restaurant"),
        ("other", "Something else"),
    ]
    private let wantOptions = [
        ("sell", "Sell products"),
        ("book", "Take bookings or orders"),
        ("rewards", "Reward regulars"),
        ("members", "A members area with sign-in"),
        ("custom", "Something built around how we work"),
    ]
    private let timings = [
        ("rush", "As soon as possible"),
        ("soon", "In the next month or two"),
        ("exploring", "Just exploring for now"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Group {
                switch step {
                case 0: question(upright: "What kind of", italic: "business is it?", note: nil) {
                    choices(businesses, selected: { business == $0 }) { business = $0 }
                }
                case 1: question(upright: "What should the app", italic: "do first?", note: "Pick all that fit.") {
                    choices(wantOptions, selected: { wants.contains($0) }) { id in
                        if wants.contains(id) { wants.remove(id) } else { wants.insert(id) }
                    }
                }
                case 2: question(upright: "When do you", italic: "need it?", note: nil) {
                    choices(timings, selected: { timing == $0 }) { timing = $0 }
                }
                case 3: question(upright: "How do you like", italic: "to talk?", note: "Calls are always optional, even the first one.") {
                    choices(TalkPref.allCases.map { ($0.rawValue, $0.label) }, selected: { talk == $0 }) { talk = $0 }
                }
                default: suggestion
                }
            }
            .id(step)
            .transition(.asymmetric(insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                                    removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
            Spacer(minLength: 0)
            footer
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
        .background(Theme.linen.ignoresSafeArea())
        .sensoryFeedback(.selection, trigger: wants)
        .sensoryFeedback(.selection, trigger: business)
        .sensoryFeedback(.selection, trigger: timing)
        .sensoryFeedback(.selection, trigger: talk)
        .sensoryFeedback(.success, trigger: step) { _, new in new == 4 }
    }

    // MARK: Pieces

    private var header: some View {
        HStack(alignment: .center) {
            if step > 0 {
                Button { go(step - 1) } label: {
                    Image(systemName: "chevron.left").font(.system(size: 15, weight: .semibold)).frame(width: 36, height: 36)
                }
                .foregroundStyle(Theme.ink)
                .accessibilityLabel("Back")
            } else {
                StudioMark(size: 15)
            }
            Spacer()
            if step < 4 {
                HStack(spacing: 4) {
                    ForEach(0..<4, id: \.self) { i in
                        Capsule().fill(i <= step ? Theme.ink : Theme.sand).frame(width: i == step ? 22 : 10, height: 4)
                    }
                }
                .animation(.snappy, value: step)
                .accessibilityLabel("Question \(step + 1) of 4")
                Spacer()
                Button("Skip") { finish() }
                    .font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.graphite)
            }
        }
        .frame(height: 44)
        .padding(.top, 8)
    }

    private func question<C: View>(upright: String, italic: String, note: String?, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(upright: upright, italic: italic, size: 38)
                .padding(.top, 28)
            if let note {
                Text(note).font(Theme.sans(14)).foregroundStyle(Theme.graphite).padding(.top, 8)
            }
            content().padding(.top, 24)
        }
    }

    private func choices(_ list: [(String, String)], selected: @escaping (String) -> Bool, tap: @escaping (String) -> Void) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(list.enumerated()), id: \.element.0) { i, item in
                Button { withAnimation(.snappy(duration: 0.2)) { tap(item.0) } } label: {
                    HStack(spacing: 12) {
                        Text(item.1).font(Theme.sans(16, weight: selected(item.0) ? .semibold : .regular))
                            .foregroundStyle(Theme.ink).multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        ZStack {
                            Circle().strokeBorder(selected(item.0) ? Theme.ink : Theme.sand, lineWidth: 1.5)
                            if selected(item.0) {
                                Circle().fill(Theme.ink).padding(4).transition(.scale.combined(with: .opacity))
                            }
                        }
                        .frame(width: 20, height: 20)
                    }
                    .padding(.vertical, 16)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if i < list.count - 1 { Rectangle().fill(Theme.hairline).frame(height: 1) }
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 14) {
            if step < 4 {
                Button(step == 3 ? "See what fits" : "Continue") { go(step + 1) }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!canContinue)
                    .opacity(canContinue ? 1 : 0.35)
                if step == 0 {
                    Button { finish(); state.selectedTab = .account } label: {
                        (Text("Already working with us? ").foregroundStyle(Theme.graphite) + Text("Sign in").foregroundStyle(Theme.ink).underline())
                            .font(Theme.sans(14))
                    }
                    #if DEBUG
                    Menu {
                        Button("As a client (Bloom & Bone)") { finish(); state.setSample("client") }
                        Button("As the studio (you)") { finish(); state.setSample("studio") }
                    } label: {
                        Text("Preview with sample data").font(Theme.sans(13, weight: .medium)).foregroundStyle(Theme.graphite)
                    }
                    #endif
                }
            } else {
                Button("See your estimate") {
                    state.estimatePlan = suggested.name
                    state.estimateRush = timing == "rush"
                    finish()
                    state.selectedTab = .estimate
                }
                .buttonStyle(PrimaryButtonStyle())
                Button("Look around first") { finish() }.buttonStyle(SecondaryButtonStyle())
            }
        }
    }

    // MARK: Suggestion

    private var suggested: Catalog.Package {
        let custom = wants.contains("custom") || (wants.contains("members") && business != "shopify")
        if custom { return Catalog.package("Custom App")! }
        if business == "shopify" || wants.contains("sell") { return Catalog.package("Shop App")! }
        return Catalog.package("Web App")!
    }

    private var reason: String {
        switch suggested.name {
        case "Shop App": return "Your Shopify products, prices, and checkout, in an iPhone app with your name on the App Store."
        case "Custom App": return "Sign-in, your own database, and screens shaped around how you already work."
        default: return "Quick to launch, works on every phone, and customers can save it to their home screen."
        }
    }

    private var suggestion: some View {
        let pkg = suggested
        let rush = timing == "rush"
        return VStack(alignment: .leading, spacing: 0) {
            Eyebrow(text: "Our suggestion").padding(.top, 28)
            SectionTitle(upright: "A", italic: pkg.name, size: 46).padding(.top, 10)
            Text(reason).font(Theme.sans(16)).foregroundStyle(Theme.graphite).padding(.top, 10)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .firstTextBaseline, spacing: 0) {
                VStack(alignment: .leading, spacing: 2) {
                    Text((pkg.fromPrice ? "from " : "") + Fmt.money(pkg.setup)).font(Theme.serif(34))
                    Text("to build").font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                }
                Spacer()
                VStack(alignment: .leading, spacing: 2) {
                    Text(Fmt.money(pkg.monthly)).font(Theme.serif(34))
                    Text("a month after launch").font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                }
                Spacer()
                VStack(alignment: .leading, spacing: 2) {
                    Text(rush ? "Rush" : pkg.timeline.replacingOccurrences(of: " to ", with: "–"))
                        .font(Theme.serif(rush ? 34 : 26))
                    Text(rush ? "+25%, starts in 3 days" : "to launch").font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                }
            }
            .padding(.vertical, 18)
            .overlay(alignment: .top) { Rectangle().fill(Theme.hairline).frame(height: 1) }
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1) }
            .padding(.top, 24)

            VStack(alignment: .leading, spacing: 9) {
                ForEach(pkg.includes.prefix(4), id: \.self) { item in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("—").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                        Text(item).font(Theme.sans(15))
                    }
                }
            }
            .padding(.top, 18)
            if talk == "messages" {
                Text("Got it: messages only. You can get a quote and build the whole app without a single call.")
                    .font(Theme.sans(13)).foregroundStyle(Theme.graphite).padding(.top, 16)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if timing == "exploring" {
                Text("No pressure. The estimate is free and nothing is booked until you sign.")
                    .font(Theme.sans(13)).foregroundStyle(Theme.graphite).padding(.top, 16)
            }
        }
    }

    // MARK: Flow

    private var canContinue: Bool {
        switch step {
        case 0: business != nil
        case 1: !wants.isEmpty
        case 2: timing != nil
        case 3: talk != nil
        default: true
        }
    }

    private func go(_ next: Int) {
        forward = next > step
        withAnimation(.spring(duration: 0.38, bounce: 0.1)) { step = max(0, next) }
    }

    private func finish() {
        if let talk { UserDefaults.standard.set(talk, forKey: "developist.talk") }
        UserDefaults.standard.set(true, forKey: "developist.welcomed")
        state.showWelcome = false
    }
}

/// The studio logo: four tiles, the first with the italic d.
struct StudioMark: View {
    var size: CGFloat = 22
    var body: some View {
        HStack(spacing: size * 0.5) {
            Grid(horizontalSpacing: size * 0.18, verticalSpacing: size * 0.18) {
                GridRow {
                    RoundedRectangle(cornerRadius: size * 0.27, style: .continuous).fill(Theme.ink).frame(width: size, height: size)
                        .overlay(Text("d").font(Theme.serif(size * 0.78, italic: true)).foregroundStyle(Theme.linen))
                    RoundedRectangle(cornerRadius: size * 0.27, style: .continuous).fill(Theme.sand).frame(width: size, height: size)
                }
                GridRow {
                    RoundedRectangle(cornerRadius: size * 0.27, style: .continuous).fill(Theme.sand).frame(width: size, height: size)
                    RoundedRectangle(cornerRadius: size * 0.27, style: .continuous).fill(Theme.ink).frame(width: size, height: size)
                }
            }
            (Text("The ").font(Theme.serif(size * 1.25)) + Text("Developist").font(Theme.serif(size * 1.25, italic: true)))
                .foregroundStyle(Theme.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("The Developist")
    }
}
