import SwiftUI

/// A bundled app screen: an asset-catalog image or a Showcase/*.jpg file.
struct ShotImage: View {
    let name: String
    var body: some View {
        if let image = Self.load(name) {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            Theme.sand
        }
    }

    static func load(_ name: String) -> UIImage? {
        UIImage(named: name) ?? Bundle.main.path(forResource: name, ofType: "jpg").flatMap(UIImage.init(contentsOfFile:))
    }
}

/// A phone-shaped frame around a screen.
struct PhoneShot: View {
    let name: String
    var width: CGFloat
    var body: some View {
        ShotImage(name: name)
            .frame(width: width, height: width * 2.174)
            .clipShape(RoundedRectangle(cornerRadius: width * 0.14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: width * 0.14, style: .continuous).strokeBorder(Theme.ink.opacity(0.10), lineWidth: 1))
            .shadow(color: Theme.ink.opacity(0.10), radius: 14, y: 8)
    }
}

/// App icon with the outline and shadow that keep light icons off the linen.
struct AppIconView: View {
    let name: String
    var size: CGFloat = 52
    var body: some View {
        Image(name).resizable().scaledToFit().frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.23, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: size * 0.23, style: .continuous).strokeBorder(Theme.ink.opacity(0.14), lineWidth: 1))
            .shadow(color: Theme.ink.opacity(0.08), radius: 1, y: 1)
            .shadow(color: Theme.ink.opacity(0.18), radius: 6, y: 5)
    }
}

/// One app we've made: its screens large, what it does, and where to get it.
struct AppShowcaseView: View {
    let app: Catalog.ShowcaseApp
    @Environment(AppState.self) private var state
    @State private var zoom: String?
    @State private var showRequest = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 14) {
                    AppIconView(name: app.icon, size: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(app.name).font(Theme.serif(30)).foregroundStyle(Theme.ink)
                        Text(app.kind).font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)

                if !app.shots.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 14) {
                            ForEach(app.shots, id: \.self) { shot in
                                Button { zoom = shot } label: { PhoneShot(name: shot, width: 214) }
                                    .buttonStyle(PressScaleStyle())
                                    .accessibilityLabel("\(app.name) screen")
                            }
                        }
                        .scrollTargetLayout()
                        .padding(.horizontal, 20)
                        .padding(.vertical, 18)
                    }
                    .scrollTargetBehavior(.viewAligned)
                    .padding(.top, 10)
                }

                VStack(alignment: .leading, spacing: 18) {
                    Text(app.about).font(Theme.sans(16)).foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    getIt
                    Rectangle().fill(Theme.hairline).frame(height: 1).padding(.vertical, 6)
                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(upright: "Want one like", italic: "this?", size: 26)
                        Text("We build apps like \(app.name) for small businesses, at a fixed price.")
                            .font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                        Button("Start a request") { showRequest = true }.buttonStyle(SecondaryButtonStyle()).padding(.top, 4)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, app.shots.isEmpty ? 24 : 4)
                .padding(.bottom, 32)
            }
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showRequest) { RequestView() }
        .fullScreenCover(item: Binding(get: { zoom.map(ZoomShot.init) }, set: { zoom = $0?.id })) { z in
            ShotZoomView(shots: app.shots, start: z.id)
        }
    }

    @ViewBuilder private var getIt: some View {
        if let link = app.link, let url = URL(string: link) {
            Link(destination: url) {
                HStack(spacing: 8) {
                    Image(systemName: app.isLive ? "apple.logo" : "arrow.up.right").font(.system(size: 14, weight: .semibold))
                    Text(app.isLive ? "View on the App Store" : app.tag == "Shopify app" ? "Visit the site" : app.tag)
                }
            }
            .buttonStyle(PrimaryButtonStyle())
        } else {
            HStack(spacing: 8) {
                Circle().fill(Theme.moss).frame(width: 7, height: 7)
                Text(app.tag == "Coming soon" ? "Coming soon to the App Store" : app.tag)
                    .font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.graphite)
            }
        }
    }
}

private struct ZoomShot: Identifiable { let id: String }

/// Full-screen screens, swipe between them, swipe down or tap Done to close.
struct ShotZoomView: View {
    let shots: [String]
    @State var start: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Theme.linen.ignoresSafeArea()
            TabView(selection: $start) {
                ForEach(shots, id: \.self) { s in
                    ShotImage(name: s).scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Theme.ink.opacity(0.10), lineWidth: 1))
                        .padding(.horizontal, 28).padding(.vertical, 56)
                        .tag(s)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: shots.count > 1 ? .always : .never))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            Button("Done") { dismiss() }
                .font(Theme.sans(15, weight: .semibold)).foregroundStyle(Theme.ink)
                .padding(.horizontal, 16).padding(.vertical, 8)
                .background(Theme.card, in: Capsule())
                .overlay(Capsule().stroke(Theme.hairline))
                .padding(.trailing, 20).padding(.top, 8)
        }
        .gesture(DragGesture().onEnded { if $0.translation.height > 120 { dismiss() } })
        .sensoryFeedback(.selection, trigger: start)
    }
}

/// Shrinks a little while pressed.
struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}
