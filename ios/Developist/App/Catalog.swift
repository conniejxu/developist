import Foundation

/// Packages, add-ons, portfolio and project templates. Mirrors the website and admin.html so prices match everywhere.
enum Catalog {
    struct Package: Identifiable, Hashable {
        var id: String { name }
        let name: String
        let setup: Int
        let monthly: Int
        let fromPrice: Bool
        let timeline: String
        let blurb: String
        let includes: [String]
        let symbol: String
    }

    static let packages: [Package] = [
        Package(name: "Web App", setup: 1500, monthly: 49, fromPrice: false, timeline: "2 to 3 weeks",
                blurb: "A mobile-friendly web app your customers can save to their home screen.",
                includes: ["Up to 5 screens in your branding", "Booking, request, or order forms", "Loyalty card or member area",
                           "Email notifications to you", "Hosting on your own domain"], symbol: "safari"),
        Package(name: "Shop App", setup: 3500, monthly: 199, fromPrice: false, timeline: "4 to 6 weeks",
                blurb: "Your Shopify store as a branded iPhone app, under your business name on the App Store.",
                includes: ["Products, collections, and checkout synced with Shopify", "Push notifications for drops and sales",
                           "Wishlist, rewards, and reorder", "App Store listing, screenshots, and review"], symbol: "bag"),
        Package(name: "Custom App", setup: 7500, monthly: 249, fromPrice: true, timeline: "6 to 10 weeks",
                blurb: "An iPhone and web app built around how your business runs.",
                includes: ["The features your business needs", "Accounts and sign-in", "Your own database and admin dashboard",
                           "Claude connector included"], symbol: "square.stack.3d.up"),
    ]

    static func package(_ name: String?) -> Package? { packages.first { $0.name == name } }

    static let monthlyIncludes = "Hosting, updates for every new iPhone release, small fixes, text or photo changes, and email support."

    struct Addon: Identifiable, Hashable {
        let id: String
        let label: String
        let note: String
    }

    static let addons: [Addon] = [
        Addon(id: "connector", label: "Claude connector", note: "+$49 a month, included with Custom App"),
        Addon(id: "rush", label: "Rush build", note: "+25% of setup"),
        Addon(id: "founding", label: "Founding client", note: "20% off setup for a case study, first 5 clients"),
    ]

    static let extras: [(String, String)] = [
        ("Extra feature or screen", "from $500"),
        ("Changes outside your plan", "$95 an hour"),
        ("Plan and mockups", "$350, credited to your build"),
        ("Android", "quoted on request"),
    ]

    struct Quote { let setup: Int; let monthly: Int }

    /// Same math as admin.html quote().
    static func quote(_ pkg: Package, addons: Set<String>, features: Int) -> Quote {
        let base = Double(pkg.setup + features * 500)
        var setup = base
        if addons.contains("rush") { setup += base * 0.25 }
        if addons.contains("founding") { setup -= base * 0.20 }
        let monthly = pkg.monthly + (addons.contains("connector") && pkg.name != "Custom App" ? 49 : 0)
        return Quote(setup: Int((setup / 50).rounded()) * 50, monthly: monthly)
    }

    // MARK: Portfolio

    struct ShowcaseApp: Identifiable, Hashable {
        var id: String { name }
        let name: String
        let line: String
        let icon: String
        let screen: String?
        let link: String?
        let tag: String
    }

    static let portfolio: [ShowcaseApp] = [
        ShowcaseApp(name: "The Gatherist", line: "Invites, RSVPs, and shared costs for hosts.", icon: "gatherist-icon", screen: "gatherist-screen",
                    link: "https://apps.apple.com/us/app/the-gatherist-party-planner/id6843156288", tag: "On the App Store"),
        ShowcaseApp(name: "Furplay", line: "Playdates, new friends, and dogs to borrow nearby.", icon: "furplay-icon", screen: "furplay-screen",
                    link: "https://apps.apple.com/us/app/furplay-dog-playdates/id6842365030", tag: "On the App Store"),
        ShowcaseApp(name: "The Recipist", line: "Save, organize, and cook from your recipes.", icon: "recipist-icon", screen: "recipist-screen",
                    link: nil, tag: "Coming soon"),
        ShowcaseApp(name: "The Okayist", line: "A daily check-in, with a backup plan for your pets.", icon: "okayist-icon", screen: "okayist-screen",
                    link: nil, tag: "Coming soon"),
        ShowcaseApp(name: "The Contentist", line: "Plan, create, and post content across platforms.", icon: "contentist-icon", screen: nil,
                    link: "https://thecontentist.app/", tag: "Visit the site"),
        ShowcaseApp(name: "The Collabist", line: "Ambassador programs and giveaways for Shopify brands.", icon: "collabist-icon", screen: nil,
                    link: "https://thecollabist.app/", tag: "Shopify app"),
        ShowcaseApp(name: "The Collectivist", line: "Partner scorecards and returns for Shopify Collective.", icon: "collectivist-icon", screen: nil,
                    link: nil, tag: "Shopify app"),
        ShowcaseApp(name: "The Hourist", line: "A planner for busy days and shared family schedules.", icon: "hourist-icon", screen: nil,
                    link: "https://thehourist.com/pages/app", tag: "Visit the site"),
        ShowcaseApp(name: "Fur Elise", line: "A branded iPhone shopping app for a pet brand.", icon: "furelise-icon", screen: nil,
                    link: nil, tag: "Coming soon"),
        ShowcaseApp(name: "Elise Galleria", line: "A branded iPhone shopping app for a pet marketplace.", icon: "elisegalleria-icon", screen: nil,
                    link: nil, tag: "Coming soon"),
    ]

    static let steps: [(String, String)] = [
        ("Tell us about your business", "Send a request here. We reply within two business days."),
        ("Get a clear quote", "A short call, then a fixed price and timeline in your project room."),
        ("Sign and start", "Sign the agreement and pay half to begin. Upload your brand files."),
        ("Test it on your phone", "Try every screen before launch and tell us what to change."),
        ("Launch and grow", "We publish it and keep it updated on your monthly plan."),
    ]

    // MARK: Request form choices (same as the website)

    static let businessTypes = ["Online store (Shopify)", "Online store (other platform)", "Local shop or boutique",
                                "Studio, salon, or service business", "Pet business", "Creator or personal brand",
                                "Nonprofit or community group", "Something else"]
    static let wants = ["Shopping app", "Booking or scheduling", "Loyalty or rewards", "Members or community",
                        "Team or internal tool", "Shopify add-on", "Not sure yet"]
    static let budgets = ["Under $1,500", "$1,500 to $3,500", "$3,500 to $7,500", "$7,500 to $15,000", "$15,000 or more", "Not sure yet"]
    static let timelines = ["As soon as possible", "In 1 to 2 months", "In 3 to 6 months", "Just exploring"]

    // MARK: Project setup (same as admin.html startProject)

    static let scopes: [String: String] = [
        "Web App": "A mobile-friendly web app your customers can save to their home screen.\n\nIncluded:\n• Up to 5 screens in your branding\n• Booking, request, or order forms\n• Loyalty card or member area\n• Email notifications to you\n• Hosting on your own domain\n\nMonthly plan: hosting, updates, small fixes and text or photo changes, and email support.",
        "Shop App": "Your Shopify store as a branded iPhone app, published under your business name on the App Store.\n\nIncluded:\n• Products, collections, and checkout synced with Shopify\n• Push notifications for drops and sales\n• Wishlist, rewards, and reorder\n• App Store listing, screenshots, and review\n\nMonthly plan: hosting, updates for every new iPhone release, small fixes and text or photo changes, and email support.",
        "Custom App": "An iPhone and web app built around how your business runs.\n\nIncluded:\n• [Describe the main features]\n• Accounts and sign-in\n• Your own database and admin dashboard\n• Claude connector\n\nMonthly plan: hosting, updates, small fixes, and email support.",
    ]

    typealias TaskSeed = (owner: String, title: String, detail: String)

    static func starterTasks(for pkg: String) -> [TaskSeed] {
        let common: [TaskSeed] = [
            ("client", "Upload your logo, brand colors, and fonts", "Use the Files section. Vector files (SVG, AI, or PDF) are best."),
            ("client", "Upload photos and any copy you want in the app", ""),
            ("client", "Tell us your main contact and the best way to reach you", "Send it as a message below."),
        ]
        let studio: [TaskSeed] = [("studio", "Kickoff call", ""), ("studio", "Design screens for your review", ""),
                                  ("studio", "Build the first version", ""), ("studio", "Send you a test version", "")]
        let apple: [TaskSeed] = [
            ("client", "Join the Apple Developer Program as an organization", "developer.apple.com/programs/enroll. You need a free D-U-N-S number for your business, which can take a week or more, so start early. Apple charges $99 a year."),
            ("client", "Invite info@thedevelopist.com to your Apple developer team as Admin", "In App Store Connect, go to Users and Access."),
            ("studio", "Submit to the App Store", ""),
        ]
        let shop: [TaskSeed] = [("client", "Approve our Shopify collaborator request", "We'll send a request from our Shopify Partner account. Approve it in Settings, then Users and permissions.")]
        let web: [TaskSeed] = [("client", "Tell us the web address you want, and give us access to your domain", "")]
        return common + (pkg == "Web App" ? web : apple) + (pkg == "Shop App" ? shop : []) + studio + [("studio", "Launch", "")]
    }

    static let agreementVersion = "2026-12-1"

    /// Same text as admin.html agreementText(). Have a lawyer review it before real clients sign.
    static func agreementText(_ p: Project) -> String {
        let setup = p.quoteSetup ?? 0
        let half = Int((Double(setup) / 2).rounded())
        let n = { (v: Int) in v.formatted(.number.grouping(.automatic)) }
        return """
        APP SERVICES AGREEMENT
        Version \(agreementVersion)

        This agreement is between The Developist LLC ("The Developist," "we") and \(p.business) ("you"), represented by \(p.clientName).

        1. The work. We will design, build, and launch the \(p.package ?? "app") described in your proposal (the "App"). Anything not listed in the proposal is outside the scope, and we'll quote it separately before doing it.

        2. Fees. Setup is $\(n(setup)). You pay $\(n(half)) (half) to start, and the rest when the App is ready to launch. The monthly plan is $\(n(p.quoteMonthly ?? 0)) a month, starting at launch, billed automatically. Payments are due within 7 days of each invoice. App Store, domain, and other third-party fees are paid directly by you.

        3. Monthly plan. It covers hosting, security updates, updates for new iPhone software, small fixes, small text or photo changes, and email support. New features and redesigns are quoted separately. The first three months are a minimum. After that you can cancel anytime with 30 days' notice.

        4. Your part. You'll provide your content (logo, photos, copy, product details), accounts the App needs (such as your Apple Developer account, Shopify store, or domain), and timely feedback. Timelines are estimates and depend on getting these from you. If the project is paused for more than 30 days while waiting on you, we may reschedule it.

        5. Ownership. Your brand, content, and customer data are always yours. Once you've paid the setup in full, you own the App's design and the parts built only for you. We keep ownership of our own reusable code, tools, and templates, and we give you a permanent license to use them as part of your App. If you leave, we'll hand over your content and data and help you move the App.

        6. Approval by app stores. We'll follow Apple's and other platforms' rules and handle the review, but we can't guarantee their approval or timing. If a platform rejects the App, we'll make reasonable changes to get it approved at no extra cost.

        7. Fixes after launch. For 30 days after launch, we'll fix bugs in the work we delivered at no charge. After that, fixes are covered by the monthly plan.

        8. Confidentiality. We each keep the other's private business information confidential. We may show the finished App in our portfolio unless you ask us not to.

        9. Limits. Neither of us is liable for indirect or lost-profit damages. Our total liability under this agreement is limited to the fees you paid us in the 12 months before the claim.

        10. Ending the agreement. Either of us can end the project with written notice. You pay for the work done up to that point, and the deposit isn't refundable once work has started.

        11. General. This agreement and your proposal are the whole agreement. Ohio law applies. Changes must be in writing, which includes messages in your project portal.

        By signing in the portal, you confirm you can agree to this on behalf of \(p.business).
        """
    }
}
