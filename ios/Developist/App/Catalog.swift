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

    /// The Developist's own packages. Another studio's packages replace these through `custom`.
    static let defaultPackages: [Package] = [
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

    /// Set by Studios.apply when the current studio has its own packages.
    static var custom: [Package]?
    static var packages: [Package] { custom ?? defaultPackages }
    /// The current studio's hourly rate for work outside a size.
    static var hourly = 95

    static func package(_ name: String?) -> Package? { packages.first { $0.name == name } }

    static let monthlyIncludes = "Hosting, updates for every new iPhone release, bug and security fixes, a monthly report, and a little tweak time each month."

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
        ("Extra screen or feature", "$500, $1,000, or from $2,000"),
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
        /// Screens, first one leads. Asset names or bundled Showcase/*.jpg names.
        let shots: [String]
        let about: String
        let kind: String
        let link: String?
        let tag: String
        var screen: String? { shots.first }
        var isLive: Bool { tag == "On the App Store" }
    }

    static let portfolio: [ShowcaseApp] = [
        ShowcaseApp(name: "The Gatherist", line: "Invites, RSVPs, and shared costs for hosts.", icon: "gatherist-icon",
                    shots: ["gatherist-screen"],
                    about: "Plan a party from one screen: invite cards, RSVPs, who's bringing what, and who owes whom. Guests reply from a link, no app needed.",
                    kind: "iPhone · iCloud sync · subscriptions",
                    link: "https://apps.apple.com/us/app/the-gatherist-party-planner/id6843156288", tag: "On the App Store"),
        ShowcaseApp(name: "Furplay", line: "Playdates, new friends, and dogs to borrow nearby.", icon: "furplay-icon",
                    shots: ["show-furplay-1", "show-furplay-2", "show-furplay-3", "show-furplay-4"],
                    about: "Swipe on dogs nearby, chat, and plan a playdate. A live dog-park map, walks that earn treats, and treats that turn into real store credit.",
                    kind: "iPhone · maps · chat · rewards",
                    link: "https://apps.apple.com/us/app/furplay-dog-playdates/id6842365030", tag: "On the App Store"),
        ShowcaseApp(name: "The Recipist", line: "Save, organize, and cook from your recipes.", icon: "recipist-icon",
                    shots: ["show-recipist-1", "show-recipist-2", "show-recipist-3", "show-recipist-4"],
                    about: "Save recipes from anywhere, cook step by step with timers, and build a grocery list sorted by aisle.",
                    kind: "iPhone · import · cook mode",
                    link: nil, tag: "Coming soon"),
        ShowcaseApp(name: "The Okayist", line: "A daily check-in, with a backup plan for your pets.", icon: "okayist-icon",
                    shots: ["show-okayist-1", "show-okayist-2", "show-okayist-3", "show-okayist-4"],
                    about: "One tap a day says you're okay. Miss it and the people you choose get a text, with a care card for your pets.",
                    kind: "iPhone · Apple Watch · SMS alerts",
                    link: nil, tag: "Coming soon"),
        ShowcaseApp(name: "The Contentist", line: "Plan, create, and post content across platforms.", icon: "contentist-icon",
                    shots: ["show-contentist-1", "show-contentist-2", "show-contentist-3", "show-contentist-4"],
                    about: "A content calendar, a shot library, and post drafts in one place, with Instagram numbers alongside.",
                    kind: "iPhone · Instagram · Claude connector",
                    link: "https://thecontentist.app/", tag: "Visit the site"),
        ShowcaseApp(name: "The Hourist", line: "A planner for busy days and shared family schedules.", icon: "hourist-icon",
                    shots: ["show-hourist-1", "show-hourist-2", "show-hourist-3", "show-hourist-4"],
                    about: "Today, week, and month views with habits, water, and mood, plus shared schedules for the whole family.",
                    kind: "iPhone · iPad · Pencil",
                    link: "https://thehourist.com/pages/app", tag: "Visit the site"),
        ShowcaseApp(name: "Fur Elise", line: "A branded shopping app for a pet brand.", icon: "furelise-icon",
                    shots: ["show-furelise-1", "show-furelise-2", "show-furelise-3", "show-furelise-4"],
                    about: "A Shopify store as its own iPhone app: collections, product pages, bundles, saved items, and checkout.",
                    kind: "Shop App · Shopify",
                    link: nil, tag: "Coming soon"),
        ShowcaseApp(name: "Elise Galleria", line: "A branded shopping app for a pet marketplace.", icon: "elisegalleria-icon",
                    shots: ["show-elisegalleria-1", "show-elisegalleria-2", "show-elisegalleria-3", "show-elisegalleria-4"],
                    about: "A multi-brand pet boutique on Shopify, with edits, shop-the-look pages, and one bag across every brand.",
                    kind: "Shop App · Shopify Collective",
                    link: nil, tag: "Coming soon"),
        ShowcaseApp(name: "The Collabist", line: "Ambassador programs and giveaways for Shopify brands.", icon: "collabist-icon",
                    shots: [],
                    about: "Brands run ambassador programs, gifted collabs, and giveaways from inside Shopify, with codes and payouts tracked.",
                    kind: "Shopify app · web",
                    link: "https://thecollabist.app/", tag: "Shopify app"),
        ShowcaseApp(name: "The Collectivist", line: "Partner scorecards and returns for Shopify Collective.", icon: "collectivist-icon",
                    shots: [],
                    about: "Scorecards for Shopify Collective partners: who ships on time, who gets returns, and who to grow with.",
                    kind: "Shopify app · web",
                    link: nil, tag: "Shopify app"),
    ]

    static let steps: [(String, String)] = [
        ("Tell us about your business", "Send a request here. We reply within two business days."),
        ("Get a clear quote", "We talk it through by message, or a short call if you prefer. Then a fixed price and timeline."),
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

    /// The usual checkpoints for a build: (kind, title, what to look for, week from start).
    static func checkpointTemplate(for pkg: String?) -> [(String, String, String, Int)] {
        switch pkg {
        case "Web App":
            return [("design", "Home and main screens", "Colors, fonts, layout, and the words on each screen.", 1),
                    ("build", "Working preview", "Try every form and link on your phone.", 2),
                    ("launch", "Launch on your domain", "Your app goes live at your web address.", 3)]
        case "Custom App":
            return [("design", "Plan and screen designs", "Every screen and how people move between them.", 2),
                    ("build", "First working version", "The main features working with sample data.", 5),
                    ("testflight", "Test build on your phone", "Install it from TestFlight and try everything.", 7),
                    ("review", "App Store review", "We submit it to Apple. Review usually takes 1 to 3 days.", 9),
                    ("launch", "Launch", "Live on the App Store.", 10)]
        default:
            return [("design", "Home and product page designs", "Colors, fonts, layout, and what leads on the home screen.", 1),
                    ("build", "Your products in the app", "Products, collections, and checkout synced with your store.", 3),
                    ("testflight", "Test build on your phone", "Install it from TestFlight, place a test order, try every screen.", 4),
                    ("review", "App Store review", "We submit it to Apple. Review usually takes 1 to 3 days.", 5),
                    ("launch", "Launch", "Live on the App Store under your business name.", 6)]
        }
    }

    static let agreementVersion = "2026-12-2"

    /// Same text as admin.html agreementText(). Have a lawyer review it before real clients sign.
    static func agreementText(_ p: Project) -> String {
        let setup = p.quoteSetup ?? 0
        let half = Int((Double(setup) / 2).rounded())
        let n = { (v: Int) in v.formatted(.number.grouping(.automatic)) }
        let mins = Explain.tweakMinutes(p.package)
        let tweak = mins >= 60 ? "\(mins / 60) hour\(mins >= 120 ? "s" : "") a month" : "\(mins) minutes a month"
        return """
        APP SERVICES AGREEMENT
        Version \(agreementVersion)

        This agreement is between The Developist LLC ("The Developist," "we") and \(p.business) ("you"), represented by \(p.clientName).

        1. The work. We will design, build, and launch the \(p.package ?? "app") described in your proposal (the "App"). Anything not listed in the proposal is outside the scope, and we'll quote it separately before doing it.

        2. Fees. Setup is $\(n(setup)). You pay $\(n(half)) (half) to start, and the rest when the App is ready to launch. The monthly plan is $\(n(p.quoteMonthly ?? 0)) a month, starting at launch, billed automatically. Payments are due within 7 days of each invoice. App Store, domain, and other third-party fees are paid directly by you.

        3. Monthly plan. It covers hosting for the parts we run, updates for new iPhone software and Apple rule changes, bug and security fixes, a monthly report, and a set amount of small tweaks each month (\(tweak)). New features, new screens, and redesigns are quoted separately as change requests. The first three months are a minimum. After that you can cancel anytime in the app, and it ends at the end of the month you've already paid for.

        3a. Changes. You can request changes anytime in your project portal. We'll tell you if a change is covered by your plan or send a price and timing first. We only do paid extras after you approve them in the portal, and approved extras are billed when they're delivered.

        3b. Approvals. When we send a checkpoint (such as designs or a test build), you can approve it or request changes in the portal. Approvals are recorded with the date. Changes to something you've already approved may be quoted as an extra.

        4. Your part. You'll provide your content (logo, photos, copy, product details), accounts the App needs (such as your Apple Developer account, Shopify store, or domain), and timely feedback. Timelines are estimates and depend on getting these from you. If the project is paused for more than 30 days while waiting on you, we may reschedule it.

        4a. Late payments. We'll remind you before payments are due. If a payment is more than 7 days late, work pauses until it's paid, and the timeline moves by the same amount. If the monthly plan is more than 14 days late, we may pause updates and the services we host after giving you written notice in the portal or by email.

        5. Ownership. Your brand, content, and customer data are always yours. Once you've paid the setup and any approved extras in full, you own the App's design and the parts built only for you. We keep ownership of our own reusable code, tools, and templates, and we give you a permanent license to use them as part of your App. At handoff we move the code to your own accounts, confirm the App is under your Apple developer account, and share logins through a password manager. If you leave, we'll hand over your content and data and give you 30 days to move what we host.

        6. Approval by app stores. We'll follow Apple's and other platforms' rules and handle the review, but we can't guarantee their approval or timing. If a platform rejects the App, we'll make reasonable changes to get it approved at no extra cost.

        7. Fixes after launch. For 30 days after launch, we'll fix bugs in the work we delivered at no charge. After that, fixes are covered by the monthly plan.

        7a. Calls and recordings. With everyone's consent, calls may be recorded and transcribed so we can share accurate notes and summaries in your portal. We'll ask before every recording, and you can say no.

        8. Confidentiality. We each keep the other's private business information confidential. We may show the finished App in our portfolio unless you ask us not to.

        9. Limits. Neither of us is liable for indirect or lost-profit damages. Our total liability under this agreement is limited to the fees you paid us in the 12 months before the claim.

        10. Ending the agreement. Either of us can end the project with written notice. You pay for the work done up to that point, and the deposit isn't refundable once work has started.

        11. General. This agreement and your proposal are the whole agreement. Ohio law applies. Changes must be in writing, which includes messages in your project portal.

        By signing in the portal, you confirm you can agree to this on behalf of \(p.business).
        """
    }
}

// MARK: Quote helper

/// Reads a request and drafts the quote: which package fits, what that package already covers,
/// and what's extra (with its size). Plain rules, so the same request always gets the same draft.
enum QuoteHelper {
    enum Size: String { case small, medium, large
        var price: Int { self == .small ? 500 : self == .medium ? 1000 : 2000 }
        var label: String { self == .small ? "Small" : self == .medium ? "Medium" : "Large" }
    }

    struct Line: Identifiable, Hashable {
        var id: String { name }
        let name: String
        /// nil when the package already covers it.
        let size: Size?
        let why: String
    }

    struct Draft {
        let package: Catalog.Package
        let packageWhy: String
        let lines: [Line]
        let rush: Bool
        let connector: Bool
        let notes: [String]
        var extras: [Line] { lines.filter { $0.size != nil } }
    }

    /// One thing a client might ask for, and how each package handles it (nil = included).
    private struct Feature {
        let name: String
        let words: [String]
        let web: Size?, shop: Size?, custom: Size?
        let webWhy: String, shopWhy: String
    }

    private static let features: [Feature] = [
        Feature(name: "Shopping and checkout", words: ["shopping app", "online store", "shopify", "products", "checkout", "sell "],
                web: .large, shop: nil, custom: nil, webWhy: "A Web App has no store built in", shopWhy: "Synced from Shopify"),
        Feature(name: "Booking or scheduling", words: ["booking", "book ", "appointment", "schedul", "reserv", "class"],
                web: nil, shop: .large, custom: nil, webWhy: "Booking forms are included", shopWhy: "Needs its own calendar and rules"),
        Feature(name: "Loyalty or rewards", words: ["loyalty", "reward", "points", "punch card", "repeat buyer"],
                web: nil, shop: nil, custom: nil, webWhy: "Loyalty card is included", shopWhy: "Rewards are included"),
        Feature(name: "Member area with sign-in", words: ["members", "member", "community", "sign-in", "login", "accounts"],
                web: nil, shop: .large, custom: nil, webWhy: "Member area is included", shopWhy: "Accounts beyond Shopify's are extra"),
        Feature(name: "Team or internal tool", words: ["team or internal", "employees", "internal tool", "inventory"],
                web: .large, shop: .large, custom: nil, webWhy: "Needs its own data and roles", shopWhy: "Needs its own data and roles"),
        Feature(name: "Order ahead", words: ["order ahead", "order-ahead", "pickup", "pre-order", "preorder"],
                web: nil, shop: nil, custom: nil, webWhy: "Order forms are included", shopWhy: "Shopify checkout covers it"),
        Feature(name: "Wishlist", words: ["wishlist", "wish list", "favorites", "save for later"],
                web: .medium, shop: nil, custom: nil, webWhy: "Saves data per customer", shopWhy: "Wishlist is included"),
        Feature(name: "Push notifications", words: ["push", "notification", "drops", "alerts"],
                web: .medium, shop: nil, custom: nil, webWhy: "Web push takes extra setup", shopWhy: "Push is included"),
        Feature(name: "Reviews", words: [" review", "reviews", "ratings", "testimonial"],
                web: .medium, shop: .medium, custom: .medium, webWhy: "Saves and shows customer posts", shopWhy: "Pulls in a reviews app"),
        Feature(name: "Quiz or product finder", words: ["quiz", "finder", "recommend"],
                web: .medium, shop: .medium, custom: .medium, webWhy: "Questions plus matching rules", shopWhy: "Questions plus matching rules"),
        Feature(name: "Reminders", words: ["reminder", "care reminders", "refill", "reorder"],
                web: .medium, shop: .small, custom: .medium, webWhy: "Scheduled messages", shopWhy: "Reorder is included; reminders are a small add"),
        Feature(name: "Subscriptions or memberships", words: ["subscription", "subscribe", "membership fee", "monthly box"],
                web: .large, shop: .large, custom: .large, webWhy: "Recurring payments", shopWhy: "Recurring payments"),
        Feature(name: "Payments in the app", words: ["payment", "pay online", "deposit", "tips"],
                web: .large, shop: nil, custom: nil, webWhy: "Card payments need Stripe setup", shopWhy: "Shopify checkout covers it"),
        Feature(name: "Gift cards or referrals", words: ["gift card", "referral", "refer a friend"],
                web: .medium, shop: .medium, custom: .medium, webWhy: "Codes and tracking", shopWhy: "Codes and tracking"),
        Feature(name: "Chat with customers", words: ["chat", "messaging", "message the"],
                web: .large, shop: .large, custom: .large, webWhy: "Live messages and alerts", shopWhy: "Live messages and alerts"),
        Feature(name: "Info pages (FAQ, size guide, About)", words: ["faq", "size guide", "about page", "info page", "menu page"],
                web: nil, shop: .small, custom: nil, webWhy: "Up to 5 screens are included", shopWhy: "One small screen each"),
        Feature(name: "Map or locations", words: [" map", "locations", "directions", "store locator"],
                web: .small, shop: .small, custom: nil, webWhy: "One screen, no new data", shopWhy: "One screen, no new data"),
    ]

    static func draft(for r: AppRequest, package forced: String? = nil) -> Draft {
        let wants = (r.wants ?? []).map { $0.lowercased() }
        let text = " " + ([r.details, r.businessType ?? ""] + wants).joined(separator: " ").lowercased()
        let type = (r.businessType ?? "").lowercased()

        // 1. Package
        var pkg: Catalog.Package
        var why: String
        if let f = Catalog.package(forced) {
            pkg = f; why = "You picked \(f.name)."
        } else if let chosen = Catalog.package(r.plan) {
            pkg = chosen; why = "They picked \(chosen.name)."
        } else if wants.contains(where: { $0.contains("team or internal") || $0.contains("shopify add-on") }) {
            pkg = Catalog.package("Custom App")!; why = "An internal tool or Shopify add-on needs a Custom App."
        } else if type.contains("shopify") || wants.contains("shopping app") {
            pkg = Catalog.package("Shop App")!; why = "They sell on Shopify, so their store becomes the app."
        } else {
            pkg = Catalog.package("Web App")!; why = "Forms, bookings, and a loyalty card fit a Web App, the simplest start."
        }

        // 2. What they asked for, matched to what the package covers
        func size(_ f: Feature, _ p: Catalog.Package) -> Size? { p.name == "Web App" ? f.web : p.name == "Shop App" ? f.shop : f.custom }
        let asked = features.filter { f in f.words.contains { text.contains($0) } }
        var lines = asked.map { f -> Line in
            let s = size(f, pkg)
            return Line(name: f.name, size: s, why: pkg.name == "Web App" ? f.webWhy : pkg.name == "Shop App" ? f.shopWhy : (s == nil ? "Part of a Custom App" : f.webWhy))
        }
        // If they chose a Web App but want a real store, a Shop App is the better fit.
        var notes: [String] = []
        if pkg.name == "Web App", type.contains("shopify") || lines.contains(where: { $0.name == "Shopping and checkout" }) {
            notes.append("They want to sell products. A Shop App would include that and push notifications; consider suggesting it.")
        }
        // Three or more large extras on a smaller package: a Custom App is simpler to price.
        let larges = lines.filter { $0.size == .large }.count
        if pkg.name != "Custom App" && larges >= 2 {
            notes.append("\(larges) large extras on a \(pkg.name). A Custom App (from $7,500) may be clearer for both of you.")
        }
        if lines.isEmpty {
            lines = [Line(name: "What they described", size: nil, why: "Nothing beyond the package stood out. Read their note to be sure.")]
        }
        if text.contains("android") { notes.append("They mention Android. It's quoted on request, so leave it out of this price and say so.") }

        let rush = (r.timeline ?? "").lowercased().contains("soon")
        let connector = text.contains("claude") || text.contains(" ai ") || text.contains("ai-")
        return Draft(package: pkg, packageWhy: why, lines: lines, rush: rush, connector: connector, notes: notes)
    }
}

// MARK: Market comparison (same figures as the website's "How we compare")

enum Market {
    struct Row: Identifiable {
        var id: String { name }
        let name: String
        let note: String
        let low: Int
        let high: Int?   // nil = "and up"
    }

    /// First-year cost of each kind of option, for this package.
    static func firstYear(package: String?, setup: Int, monthly: Int) -> (us: Int, rows: [Row]) {
        var rows = [Row(name: "App builder subscription", note: "You design and set it up yourself", low: 150 * 12, high: 1300 * 12)]
        if package == "Shop App" {
            rows.append(Row(name: "Premium shopping app platform", note: "Done with you, on their templates", low: 500 * 12, high: 2850 * 12))
        }
        rows.append(Row(name: "App agency", note: "Fully custom, for larger budgets", low: 40_000, high: nil))
        return (setup + monthly * 12, rows)
    }

    static func range(_ r: Row) -> String {
        r.high.map { "\(short(r.low)) to \(short($0))" } ?? "\(short(r.low))+"
    }

    static func short(_ v: Int) -> String {
        v >= 1000 ? (v % 1000 == 0 ? "$\(v / 1000)k" : String(format: "$%.1fk", Double(v) / 1000)) : "$\(v)"
    }
}
