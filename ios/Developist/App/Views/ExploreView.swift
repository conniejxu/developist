import SwiftUI

/// Open to everyone: who we are, apps we've shipped, packages, how it works.
struct ExploreView: View {
    @Environment(AppState.self) private var state
    @State private var showRequest = false
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    hero
                    screens
                    packages
                    howItWorks
                    shipped
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .linenScreen()
            .sheet(isPresented: $showRequest) { RequestView() }
            .navigationDestination(for: Catalog.Package.self) { PackageDetailView(pkg: $0) }
            .navigationDestination(for: Catalog.ShowcaseApp.self) { AppShowcaseView(app: $0) }
            .onAppear { if Demo.screen == "app", path.isEmpty, let app = Catalog.portfolio.first(where: { $0.name == "Furplay" }) { path.append(app) } }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            Eyebrow(text: "The Developist")
                .padding(.top, 12)
            SectionTitle(upright: "Let's build your", italic: "app together.", size: 42)
            Text("We design and build apps for small shops and studios. You'll see the full price before we start, and we're here for updates and fixes once your app is live.")
                .font(Theme.sans(16)).foregroundStyle(Theme.graphite)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button("Start a request") { showRequest = true }.buttonStyle(PrimaryButtonStyle())
                Button("Get an estimate") { state.selectedTab = .estimate }.buttonStyle(SecondaryButtonStyle())
            }
            .padding(.top, 4)
        }
    }

    /// A screen from every app; tap one to see the app.
    private var screens: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 14) {
                ForEach(Catalog.portfolio.filter { !$0.shots.isEmpty }) { app in
                    NavigationLink(value: app) {
                        VStack(alignment: .leading, spacing: 10) {
                            PhoneShot(name: app.shots[0], width: 158)
                            HStack(spacing: 8) {
                                AppIconView(name: app.icon, size: 22)
                                Text(app.name).font(Theme.sans(13, weight: .semibold)).foregroundStyle(Theme.ink).lineLimit(1)
                            }
                        }
                    }
                    .buttonStyle(PressScaleStyle())
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, 20)
            .padding(.vertical, 6)
        }
        .scrollTargetBehavior(.viewAligned)
        .padding(.horizontal, -20)
    }

    private var packages: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(upright: "What we", italic: "build", size: 30)
            ForEach(Catalog.packages) { pkg in
                NavigationLink(value: pkg) { PackageCard(pkg: pkg) }.buttonStyle(.plain)
            }
            Text("Plus a monthly plan: " + Catalog.monthlyIncludes.prefix(1).lowercased() + Catalog.monthlyIncludes.dropFirst())
                .font(Theme.sans(13)).foregroundStyle(Theme.graphite)
        }
    }

    private var howItWorks: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(upright: "How it", italic: "works", size: 30)
            ForEach(Array(Catalog.steps.enumerated()), id: \.offset) { i, step in
                HStack(alignment: .top, spacing: 14) {
                    Text("\(i + 1)").font(Theme.serif(26, italic: true)).frame(width: 26)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(step.0).font(Theme.sans(15, weight: .semibold))
                        Text(step.1).font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                    }
                }
            }
        }
        .card()
    }

    private var shipped: some View {
        VStack(alignment: .leading, spacing: 4) {
            SectionTitle(upright: "Apps we've", italic: "made", size: 30).padding(.bottom, 8)
            ForEach(Array(Catalog.portfolio.enumerated()), id: \.element.id) { i, app in
                NavigationLink(value: app) {
                    HStack(spacing: 14) {
                        AppIconView(name: app.icon, size: 48)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(app.name).font(Theme.sans(15, weight: .semibold)).foregroundStyle(Theme.ink)
                            Text(app.line).font(Theme.sans(13)).foregroundStyle(Theme.graphite).multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 8)
                        Text(app.isLive ? "App Store" : app.tag == "Coming soon" ? "Soon" : app.tag == "Shopify app" ? "Shopify" : "Web")
                            .font(Theme.sans(11, weight: .medium)).foregroundStyle(app.isLive ? Theme.moss : Theme.graphite)
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.sand)
                    }
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if i < Catalog.portfolio.count - 1 { Rectangle().fill(Theme.hairline).frame(height: 1).padding(.leading, 62) }
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 12) {
            SectionTitle(upright: "Have an idea for", italic: "an app?", size: 28)
                .multilineTextAlignment(.center)
            Button("Tell us about it") { showRequest = true }.buttonStyle(PrimaryButtonStyle())
            Link("thedevelopist.com", destination: SupabaseConfig.site)
                .font(Theme.sans(13, weight: .medium)).foregroundStyle(Theme.graphite)
        }
        .frame(maxWidth: .infinity)
        .card()
    }
}

struct PackageCard: View {
    let pkg: Catalog.Package
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(pkg.name).font(Theme.serif(26))
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.graphite)
            }
            Text(pkg.blurb).font(Theme.sans(14)).foregroundStyle(Theme.graphite).multilineTextAlignment(.leading)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text((pkg.fromPrice ? "from " : "") + Fmt.money(pkg.setup)).font(Theme.sans(17, weight: .semibold))
                Text("setup").font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                Text("+ \(Fmt.money(pkg.monthly))/mo").font(Theme.sans(15, weight: .medium)).padding(.leading, 6)
                Spacer()
                Text(pkg.timeline).font(Theme.sans(12, weight: .medium)).foregroundStyle(Theme.graphite)
            }
        }
        .foregroundStyle(Theme.ink)
        .card()
    }
}

struct PackageDetailView: View {
    let pkg: Catalog.Package
    @Environment(AppState.self) private var state
    @State private var showRequest = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                SectionTitle(upright: "The", italic: pkg.name, size: 40)
                Text(pkg.blurb).font(Theme.sans(16)).foregroundStyle(Theme.graphite)
                VStack(alignment: .leading, spacing: 10) {
                    Eyebrow(text: "Included")
                    ForEach(pkg.includes, id: \.self) { item in
                        Label { Text(item).font(Theme.sans(15)) } icon: { Image(systemName: "checkmark").font(.system(size: 13, weight: .semibold)) }
                    }
                }.card()
                VStack(alignment: .leading, spacing: 8) {
                    Eyebrow(text: "Price")
                    Text((pkg.fromPrice ? "From " : "") + Fmt.money(pkg.setup) + " setup").font(Theme.serif(30))
                    Text("+ \(Fmt.money(pkg.monthly)) a month after launch, 3-month minimum").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                    Text("Half to start, half at launch. Usually \(pkg.timeline).").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                }.card()
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 0) { Eyebrow(text: "Monthly plan"); InfoButton(topic: .membership) }
                    Text(Catalog.monthlyIncludes).font(Theme.sans(14))
                    HStack(spacing: 0) { Text("Cancel anytime in the app after 3 months.").font(Theme.sans(13)).foregroundStyle(Theme.graphite); InfoButton(topic: .cancel) }
                }.card()
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 0) { Eyebrow(text: "Extras"); InfoButton(topic: .extras) }
                    ForEach(Catalog.extras, id: \.0) { e in
                        HStack { Text(e.0).font(Theme.sans(14)); Spacer(); Text(e.1).font(Theme.sans(14, weight: .medium)) }
                    }
                }.card()
                if pkg.name == "Shop App" {
                    Text("Your app is published under your own business name, so you'll need an Apple Developer account for your business. We'll walk you through it.")
                        .font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                }
                Button("Request a \(pkg.name)") {
                    state.requestDraftPlan = pkg.name
                    showRequest = true
                }.buttonStyle(PrimaryButtonStyle())
            }
            .padding(20)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showRequest) { RequestView() }
    }
}
