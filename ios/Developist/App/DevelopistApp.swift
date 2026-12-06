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
    /// Bumped when sample mode turns on or off, so every screen reloads its data.
    var sampleEpoch = 0
    var inSample: Bool { Demo.role != nil }
    /// First open: a few questions before the studio page (never shown once answered or skipped).
    var showWelcome = Demo.screen == "welcome" || Demo.screen == "talk" || (!UserDefaults.standard.bool(forKey: "developist.welcomed") && !API.shared.isSignedIn && Demo.role == nil)
    /// Prefill for the estimate from the welcome questions.
    var estimatePlan: String?
    var estimateRush = false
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
        guard API.shared.isSignedIn else {
            isAdmin = false
            await Studios.shared.restoreClientStudio()
            return
        }
        // Studios this person works at (studios.sql). Before that's live, fall back to the admin check.
        await Studios.shared.load()
        if Demo.role != nil { isAdmin = Demo.role == "studio"; return }
        if Studios.shared.live {
            isAdmin = !Studios.shared.mine.isEmpty
            UserDefaults.standard.set(isAdmin, forKey: "developist.isAdmin")
        } else if let admin: Bool = try? await API.shared.rpc("is_developist_admin") {
            isAdmin = admin
            UserDefaults.standard.set(admin, forKey: "developist.isAdmin")
        }
        if !isAdmin { await Studios.shared.restoreClientStudio() }
        Push.registerIfAllowed()
    }

    #if DEBUG
    /// Sample mode: "client" (Maya at Bloom & Bone) or "studio" (you), or nil to leave it.
    @MainActor
    func setSample(_ role: String?) {
        Demo.set(role)
        API.shared.useSampleSession()
        signedIn = API.shared.isSignedIn
        email = API.shared.email
        if let role {
            isAdmin = role == "studio"
            studioMode = true
            selectedTab = role == "studio" ? .today : .project
            Studios.shared.reset()
            Task { await refreshRole() }
        } else {
            Studios.shared.reset()
            isAdmin = UserDefaults.standard.bool(forKey: "developist.isAdmin")
            selectedTab = isAdmin && studioMode ? .today : .explore
            Task { await refreshRole() }
        }
        sampleEpoch += 1
    }
    #endif

    @MainActor
    func signOut() {
        #if DEBUG
        if Demo.role != nil { setSample(nil); return }
        #endif
        API.shared.signOut()
        Studios.shared.reset()
        signedIn = false; email = nil; isAdmin = false
        UserDefaults.standard.set(false, forKey: "developist.isAdmin")
        selectedTab = .explore
    }
}

struct RootView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var state = state
        VStack(spacing: 0) {
            #if DEBUG
            if state.inSample && !Demo.launchedForScreens { SampleBar() }
            #endif
            tabs
        }
        .background(Theme.linen.ignoresSafeArea())
        .fullScreenCover(isPresented: $state.showWelcome) { WelcomeView() }
    }

    private var tabs: some View {
        @Bindable var state = state
        return TabView(selection: $state.selectedTab) {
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
                    .tabItem { Label("Studio", systemImage: "house") }.tag(AppState.Tab.explore)
                EstimateView()
                    .tabItem { Label("Estimate", systemImage: "tag") }.tag(AppState.Tab.estimate)
                ClientHomeView()
                    .tabItem { Label("My project", systemImage: "folder") }.tag(AppState.Tab.project)
            }
            AccountView()
                .tabItem { Label("Account", systemImage: "person.crop.circle") }.tag(AppState.Tab.account)
        }
        .id(state.sampleEpoch)
        .sensoryFeedback(.selection, trigger: state.selectedTab)
        .onAppear {
            let look = UITabBarAppearance()
            look.configureWithOpaqueBackground()
            look.backgroundColor = UIColor(Theme.linen)
            UITabBar.appearance().standardAppearance = look
            UITabBar.appearance().scrollEdgeAppearance = look
            // Clear at the top of a page; linen with a hairline once content scrolls under it.
            let title: [NSAttributedString.Key: Any] = [.font: UIFont(name: "Inter-SemiBold", size: 16) ?? .systemFont(ofSize: 16)]
            let edge = UINavigationBarAppearance()
            edge.configureWithTransparentBackground()
            edge.titleTextAttributes = title
            let scrolled = UINavigationBarAppearance()
            scrolled.configureWithOpaqueBackground()
            scrolled.backgroundColor = UIColor(Theme.linen)
            scrolled.shadowColor = UIColor(Theme.hairline)
            scrolled.titleTextAttributes = title
            UINavigationBar.appearance().standardAppearance = scrolled
            UINavigationBar.appearance().compactAppearance = scrolled
            UINavigationBar.appearance().scrollEdgeAppearance = edge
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
