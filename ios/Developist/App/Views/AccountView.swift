import SwiftUI

struct AccountView: View {
    @Environment(AppState.self) private var state
    @State private var confirmDelete = false
    @State private var error: String?
    @State private var deleting = false
    @State private var showExplore = false
    @State private var openHours = Demo.screen == "availability"
    @State private var openStudio = Demo.screen == "studio"
    @State private var startStudio = Demo.screen == "start"
    @State private var joinStudio = Demo.screen == "join"
    @State private var studios = Studios.shared

    var body: some View {
        @Bindable var state = state
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    studioLogo.padding(.top, 8)
                    if state.signedIn {
                        VStack(alignment: .leading, spacing: 6) {
                            Eyebrow(text: "Signed in")
                            Text(state.email ?? "").font(Theme.sans(16, weight: .medium))
                            if state.isAdmin { Text("Studio account").font(Theme.sans(13)).foregroundStyle(Theme.graphite) }
                        }.card()
                        if state.isAdmin {
                            Toggle(isOn: $state.studioMode) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Studio mode").font(Theme.sans(15, weight: .medium))
                                    Text("Turn off to see the app the way clients do.").font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                                }
                            }.card()
                        }
                        if state.isAdmin && state.studioMode {
                            Button { openStudio = true } label: {
                                RoomRow(symbol: "paintpalette", title: studios.current.name,
                                        detail: "Name, prices, agreement, team, plan", alert: false)
                            }.buttonStyle(.plain)
                            Button { openHours = true } label: {
                                RoomRow(symbol: "calendar", title: "When clients can book", detail: "Hours, call lengths, notice, days off", alert: false)
                            }.buttonStyle(.plain)
                            Button { showExplore = true } label: {
                                RoomRow(symbol: "globe", title: "Your public studio page", detail: "What new clients see", alert: false)
                            }.buttonStyle(.plain)
                        }
                        if !(state.isAdmin && state.studioMode) { clientStudioRow }
                        if studios.live || state.inSample {
                            Button { startStudio = true } label: {
                                RoomRow(symbol: "building.2", title: state.isAdmin ? "Start another studio" : "Run your own studio",
                                        detail: "For developers and agencies. Starts free.", alert: false)
                            }.buttonStyle(.plain)
                        }
                        Button("Turn on notifications") { Push.requestAndRegister() }.buttonStyle(SecondaryButtonStyle())
                        Button("Sign out") { state.signOut() }.buttonStyle(SecondaryButtonStyle())
                    } else {
                        SignInView(title: "Sign in to your project.")
                        clientStudioRow
                    }

                    #if DEBUG
                    SampleModeCard()
                    #endif

                    VStack(alignment: .leading, spacing: 12) {
                        Eyebrow(text: "The Developist")
                        Link("Website", destination: SupabaseConfig.site)
                        Link("Email us", destination: URL(string: "mailto:info@thedevelopist.com")!)
                        Link("Privacy", destination: URL(string: "https://thedevelopist.com/privacy/")!)
                        Link("Terms", destination: URL(string: "https://thedevelopist.com/terms/")!)
                    }
                    .font(Theme.sans(15, weight: .medium))
                    .card()

                    if state.signedIn {
                        Button(deleting ? "Deleting..." : "Delete my account") { confirmDelete = true }
                            .font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.clay)
                            .frame(maxWidth: .infinity)
                        if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
                    }
                    Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                        .font(Theme.sans(11)).foregroundStyle(Theme.graphite).frame(maxWidth: .infinity)
                }
                .padding(20)
            }
            .linenScreen()
            .sheet(isPresented: $showExplore) { ExploreView() }
            .navigationDestination(isPresented: $openHours) { AvailabilityView() }
            .navigationDestination(isPresented: $openStudio) { StudioSetupView() }
            .sheet(isPresented: $startStudio) { StartStudioView { state.isAdmin = true; state.studioMode = true; openStudio = true } }
            .sheet(isPresented: $joinStudio) { JoinStudioView() }
            .confirmationDialog("Delete your account?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete account", role: .destructive) { Task { await deleteAccount() } }
            } message: {
                Text("This removes your Developist data and devices. Signed agreements and payment records for active projects are kept as business records, and you can ask us for a copy anytime.")
            }
        }
    }

    private var studioLogo: some View { StudioMark(size: 22) }

    /// Clients: which studio their requests go to, or a way to join one.
    @ViewBuilder private var clientStudioRow: some View {
        if !studios.current.isHouse && studios.mine.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Eyebrow(text: "Your studio")
                Text(studios.current.name).font(Theme.serif(26))
                Text("Your requests and projects go to them.").font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                if studios.current.planInfo == .starter {
                    Text("Powered by The Developist").font(Theme.sans(11)).foregroundStyle(Theme.graphite)
                }
                Button("Switch studio") { joinStudio = true }.font(Theme.sans(14, weight: .semibold)).padding(.top, 4)
            }
            .card()
        } else if !state.isAdmin {
            Button { joinStudio = true } label: {
                RoomRow(symbol: "link", title: "Working with another studio?", detail: "Add their link or code", alert: false)
            }.buttonStyle(.plain)
        }
    }

    private func deleteAccount() async {
        deleting = true; error = nil; defer { deleting = false }
        do {
            let _: String = try await API.shared.rpc("developist_delete_me")
            state.signOut()
        } catch {
            self.error = "Couldn't delete it right now (\(error.localizedDescription)). Email info@thedevelopist.com and we'll delete it within 2 days."
        }
    }
}
