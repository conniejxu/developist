import SwiftUI

struct AccountView: View {
    @Environment(AppState.self) private var state
    @State private var confirmDelete = false
    @State private var error: String?
    @State private var deleting = false
    @State private var showExplore = false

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
                            NavigationLink { AvailabilityView() } label: {
                                RoomRow(symbol: "calendar.badge.clock", title: "When clients can book", detail: "Days, hours, and notice", alert: false)
                            }.buttonStyle(.plain)
                            Button { showExplore = true } label: {
                                RoomRow(symbol: "sparkles", title: "Your public studio page", detail: "What new clients see", alert: false)
                            }.buttonStyle(.plain)
                        }
                        Button("Turn on notifications") { Push.requestAndRegister() }.buttonStyle(SecondaryButtonStyle())
                        Button("Sign out") { state.signOut() }.buttonStyle(SecondaryButtonStyle())
                    } else {
                        SignInView(title: "Sign in to your project.")
                    }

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
            .confirmationDialog("Delete your account?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete account", role: .destructive) { Task { await deleteAccount() } }
            } message: {
                Text("This removes your Developist data and devices. Signed agreements and payment records for active projects are kept as business records, and you can ask us for a copy anytime.")
            }
        }
    }

    /// The studio logo: the four-tile grid with the italic d (the app icon is the braces).
    private var studioLogo: some View {
        HStack(spacing: 12) {
            Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                GridRow {
                    RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.ink).frame(width: 22, height: 22)
                        .overlay(Text("d").font(Theme.serif(17, italic: true)).foregroundStyle(Theme.linen))
                    RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.sand).frame(width: 22, height: 22)
                }
                GridRow {
                    RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.sand).frame(width: 22, height: 22)
                    RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.ink).frame(width: 22, height: 22)
                }
            }
            (Text("The ").font(Theme.serif(30)) + Text("Developist").font(Theme.serif(30, italic: true)))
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
