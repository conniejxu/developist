import SwiftUI
import UserNotifications

@main
struct DevelopistApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var state = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(state)
                .tint(Theme.ink)
                .keyboardDismissable()
                .task { await state.refreshRole() }
        }
    }
}

/// Who is signed in and what they can see.
@Observable
final class AppState {
    var signedIn = API.shared.isSignedIn
    var email: String? = API.shared.email
    var isAdmin = Demo.role.map { $0 == "studio" } ?? UserDefaults.standard.bool(forKey: "developist.isAdmin")
    /// Admins can flip to see the app as a client would.
    var studioMode = UserDefaults.standard.object(forKey: "developist.studioMode") as? Bool ?? true {
        didSet { UserDefaults.standard.set(studioMode, forKey: "developist.studioMode") }
    }
    var selectedTab: Tab = Demo.startTab
    /// Prefill for the request form when someone taps "Request this" on an estimate.
    var requestDraftPlan: String?
    var requestDraftNote: String?

    enum Tab: Hashable { case explore, estimate, project, today, requests, projects, money, account }

    var showStudio: Bool { isAdmin && studioMode }

    @MainActor
    func didSignIn() async {
        signedIn = true
        email = API.shared.email
        await refreshRole()
        selectedTab = showStudio ? .today : .project
        Push.requestAndRegister()
    }

    @MainActor
    func refreshRole() async {
        guard API.shared.isSignedIn else { isAdmin = false; return }
        if let admin: Bool = try? await API.shared.rpc("is_developist_admin") {
            isAdmin = admin
            UserDefaults.standard.set(admin, forKey: "developist.isAdmin")
        }
        Push.registerIfAllowed()
    }

    @MainActor
    func signOut() {
        API.shared.signOut()
        signedIn = false; email = nil; isAdmin = false
        UserDefaults.standard.set(false, forKey: "developist.isAdmin")
        selectedTab = .explore
    }
}

struct RootView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var state = state
        TabView(selection: $state.selectedTab) {
            if state.showStudio {
                StudioHomeView()
                    .tabItem { Label("Today", systemImage: "sun.max") }.tag(AppState.Tab.today)
                StudioRequestsView()
                    .tabItem { Label("Requests", systemImage: "tray") }.tag(AppState.Tab.requests)
                StudioProjectsView()
                    .tabItem { Label("Projects", systemImage: "square.grid.2x2") }.tag(AppState.Tab.projects)
                MoneyView()
                    .tabItem { Label("Money", systemImage: "chart.bar") }.tag(AppState.Tab.money)
            } else {
                ExploreView()
                    .tabItem { Label("Studio", systemImage: "sparkles") }.tag(AppState.Tab.explore)
                EstimateView()
                    .tabItem { Label("Estimate", systemImage: "dollarsign.circle") }.tag(AppState.Tab.estimate)
                ClientHomeView()
                    .tabItem { Label("My project", systemImage: "folder") }.tag(AppState.Tab.project)
            }
            AccountView()
                .tabItem { Label("Account", systemImage: "person.crop.circle") }.tag(AppState.Tab.account)
        }
        .onAppear {
            let look = UITabBarAppearance()
            look.configureWithOpaqueBackground()
            look.backgroundColor = UIColor(Theme.linen)
            UITabBar.appearance().standardAppearance = look
            UITabBar.appearance().scrollEdgeAppearance = look
            let nav = UINavigationBarAppearance()
            nav.configureWithTransparentBackground()
            nav.titleTextAttributes = [.font: UIFont(name: "Inter-SemiBold", size: 16) ?? .systemFont(ofSize: 16)]
            UINavigationBar.appearance().standardAppearance = nav
            UINavigationBar.appearance().scrollEdgeAppearance = nav
        }
    }
}

// MARK: Push notifications

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Keyboard.install()
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        let token = deviceToken.map { String(format: "%02x", $0) }.joined()
        Task { await Push.save(token: token) }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}

enum Push {
    static func requestAndRegister() {
        Task {
            let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            if granted { await MainActor.run { UIApplication.shared.registerForRemoteNotifications() } }
        }
    }

    static func registerIfAllowed() {
        Task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            if settings.authorizationStatus == .authorized {
                await MainActor.run { UIApplication.shared.registerForRemoteNotifications() }
            }
        }
    }

    /// Saved through developist_register_device (backend/app.sql). Quietly does nothing until that's run.
    static func save(token: String) async {
        guard API.shared.isSignedIn else { return }
        #if DEBUG
        let env = "development"
        #else
        let env = "production"
        #endif
        try? await API.shared.rpcVoid("developist_register_device", ["p_token": token, "p_env": env])
    }
}
