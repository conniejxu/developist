import Foundation

/// Sample mode: the whole app running on realistic sample data, kept in memory, so you can try both sides
/// (client and studio) without touching real projects. Debug builds only. Turn it on from Account
/// ("Sample mode") or the welcome screen, or launch with `-demo client` / `-demo studio`
/// (optionally `-tab ...` and `-screen ...` for screenshots). Release builds never read any of this.
enum Demo {
    #if DEBUG
    static var role: String? = UserDefaults.standard.string(forKey: "demo")
        ?? UserDefaults.standard.string(forKey: "developist.sample")

    /// Switches sample mode on (client or studio) or off (nil), and starts the sample data fresh.
    static func set(_ newRole: String?) {
        role = newRole
        UserDefaults.standard.set(newRole, forKey: "developist.sample")
        UserDefaults.standard.removeObject(forKey: "demo")
        db = [:]
    }
    #else
    static var role: String? { nil }
    #endif

    #if DEBUG
    /// Launched with `-demo` for screenshots: no sample banner.
    static let launchedForScreens = UserDefaults.standard.string(forKey: "demo") != nil
    #else
    static let launchedForScreens = false
    #endif

    static let clientEmail = "maya@bloomandbone.co"
    static let staffEmail = "jess@bloomandbone.co"
    static let studioEmail = "info@thedevelopist.com"
    #if DEBUG
    /// `-as staff` signs in as Jess, a staff teammate on Bloom & Bone, to see what staff can and can't do.
    static let asStaff = UserDefaults.standard.string(forKey: "as") == "staff"
    #else
    static let asStaff = false
    #endif
    static var email: String { role == "studio" ? (asPine ? pineOwner : studioEmail) : asStaff ? staffEmail : clientEmail }

    static var startTab: AppState.Tab {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "tab") {
        case "estimate": return .estimate
        case "project": return .project
        case "requests": return .requests
        case "projects": return .projects
        case "today": return .today
        case "money": return .money
        case "account": return .account
        default: return .explore
        }
        #else
        return .explore
        #endif
    }

    private static func iso(daysAgo: Double) -> String { API.iso(Date().addingTimeInterval(-daysAgo * 86_400)) }
    private static func day(_ daysAgo: Int) -> String { Day.string(Date().addingTimeInterval(Double(-daysAgo) * 86_400)) }
    /// A time n days from now at a given hour.
    private static func at(days: Int, hour: Int) -> String {
        let d = Calendar.current.date(byAdding: .day, value: days, to: Calendar.current.startOfDay(for: Date()))!
        return API.iso(Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: d)!)
    }

    static let bloom = "11111111-1111-4111-8111-111111111111"
    static let harbor = "22222222-2222-4222-8222-222222222222"
    static let kettle = "33333333-3333-4333-8333-333333333333"
    static let sol = "44444444-4444-4444-8444-444444444444"

    private static var projects: [[String: Any]] {
        [
            ["id": bloom, "created_at": iso(daysAgo: 21), "updated_at": iso(daysAgo: 1), "client_name": "Maya Chen",
             "client_email": "maya@bloomandbone.co", "business": "Bloom & Bone", "package": "Shop App",
             "scope": Catalog.scopes["Shop App"]!, "timeline": "4 to 6 weeks", "quote_setup": 2800, "quote_monthly": 199,
             "founding": true, "stage": "building", "agreement_version": Catalog.agreementVersion,
             "agreement_text": "APP SERVICES AGREEMENT\nVersion \(Catalog.agreementVersion)\n\n(sample)",
             "agreement_signed_name": "Maya Chen", "agreement_signed_at": iso(daysAgo: 18),
             "deposit_link": "https://buy.stripe.com/test", "final_link": "", "deposit_paid_at": iso(daysAgo: 4),
             "test_link": "https://testflight.apple.com/", "next_step": "Review the product page designs we sent on Friday.",
             "start_date": day(18), "due_date": day(-24), "plan_status": "none", "talk": "either"],
            ["id": harbor, "created_at": iso(daysAgo: 40), "updated_at": iso(daysAgo: 9), "client_name": "Jon Ruiz",
             "client_email": "jon@harborcoffee.com", "business": "Harbor Coffee", "package": "Web App",
             "timeline": "2 to 3 weeks", "quote_setup": 1500, "quote_monthly": 49, "stage": "testing",
             "agreement_signed_name": "Jon Ruiz", "agreement_signed_at": iso(daysAgo: 35), "deposit_paid_at": iso(daysAgo: 34),
             "final_link": "https://buy.stripe.com/test", "start_date": day(33), "due_date": day(-3)],
            ["id": kettle, "created_at": iso(daysAgo: 6), "updated_at": iso(daysAgo: 2), "client_name": "Priya Nair",
             "client_email": "priya@kettleandclay.com", "business": "Kettle & Clay", "package": "Custom App",
             "timeline": "6 to 10 weeks", "quote_setup": 7500, "quote_monthly": 249, "stage": "agreement",
             "agreement_text": "(sample)", "talk": "messages"],
            ["id": sol, "created_at": iso(daysAgo: 90), "updated_at": iso(daysAgo: 20), "client_name": "Ana Silva",
             "client_email": "ana@solstudio.co", "business": "Sol Pilates", "package": "Web App", "quote_setup": 1500,
             "quote_monthly": 49, "stage": "launched", "deposit_paid_at": iso(daysAgo: 80), "final_paid_at": iso(daysAgo: 60),
             "monthly_started_at": iso(daysAgo: 60), "live_link": "https://thedevelopist.com", "plan_status": "active",
             "agreement_signed_at": iso(daysAgo: 85), "minimum_until": day(-30), "handoff": ["paid": day(60), "code": day(59), "apple": day(59), "logins": day(58), "video": day(58), "warranty": day(58)],
             "handoff_done_at": iso(daysAgo: 58), "warranty_until": day(28)],
        ]
    }

    private static var tasks: [[String: Any]] {
        let seeds = Catalog.starterTasks(for: "Shop App")
        var rows: [[String: Any]] = []
        for (i, t) in seeds.enumerated() {
            let done = i < 3 || (i == 4) || (i == 7) || (i == 8)
            rows.append(["id": UUID().uuidString, "project_id": bloom, "sort": i, "owner": t.owner, "title": t.title,
                         "detail": t.detail, "done_at": done ? iso(daysAgo: Double(12 - i)) : NSNull()])
        }
        for (i, t) in Catalog.starterTasks(for: "Web App").enumerated() {
            rows.append(["id": UUID().uuidString, "project_id": harbor, "sort": i, "owner": t.owner, "title": t.title,
                         "detail": t.detail, "done_at": i < 7 ? iso(daysAgo: 20) : NSNull()])
        }
        return rows
    }

    private static var messages: [[String: Any]] {
        [
            ["id": UUID().uuidString, "project_id": bloom, "created_at": iso(daysAgo: 6), "from_studio": true, "kind": "update",
             "sender_email": "info@thedevelopist.com", "body": "Kickoff done! Your logo, colors, and product photos are in. Designs for the home and product pages are next."],
            ["id": UUID().uuidString, "project_id": bloom, "created_at": iso(daysAgo: 3), "from_studio": false, "kind": "message",
             "sender_email": "maya@bloomandbone.co", "body": "Love the colors. Can the home screen lead with our new treat collection?"],
            ["id": UUID().uuidString, "project_id": bloom, "created_at": iso(daysAgo: 2.9), "from_studio": true, "kind": "message",
             "sender_email": "info@thedevelopist.com", "body": "Yes! I'll put the treats up top and send the updated design by Friday."],
            ["id": UUID().uuidString, "project_id": bloom, "created_at": iso(daysAgo: 1), "from_studio": true, "kind": "update",
             "sender_email": "info@thedevelopist.com", "body": "Product page designs are ready for your review. Building checkout next."],
            ["id": UUID().uuidString, "project_id": harbor, "created_at": iso(daysAgo: 9), "from_studio": true, "kind": "update",
             "sender_email": "info@thedevelopist.com", "body": "Test link is ready. Try ordering ahead and tell us what to change."],
        ]
    }

    private static var requests: [[String: Any]] {
        [
            ["id": pawsRequest, "created_at": iso(daysAgo: 0.2), "name": "Leah Park", "email": "leah@pawsandpine.com",
             "business": "Paws & Pine", "business_type": "Online store (Shopify)", "wants": ["Shopping app", "Loyalty or rewards"],
             "details": "We sell handmade dog collars on Shopify and want our own app with rewards for repeat buyers, a size guide, and booking for custom fittings.",
             "plan": "Shop App", "budget": "$3,500 to $7,500", "timeline": "In 1 to 2 months", "status": "new", "talk": "messages"],
            ["id": UUID().uuidString, "created_at": iso(daysAgo: 2), "name": "Sam Ortiz", "email": "sam@ortizcuts.com",
             "business": "Ortiz Cuts", "business_type": "Studio, salon, or service business", "wants": ["Booking or scheduling"],
             "details": "Barbershop with 4 chairs. Need online booking and a loyalty card.", "plan": "Web App",
             "status": "call", "follow_up": String(iso(daysAgo: -1).prefix(10)), "talk": "calls", "budget": "$1,500 to $3,500"],
            ["id": UUID().uuidString, "created_at": iso(daysAgo: 4), "name": "Dana Lee", "email": "dana@greenroomplants.com",
             "business": "Greenroom Plants", "details": "Plant shop wants a members app with care reminders.", "plan": "Custom App",
             "status": "quoted", "package": "Custom App", "quote_setup": 7500, "quote_monthly": 249],
            ["id": UUID().uuidString, "created_at": iso(daysAgo: 25), "name": "Maya Chen", "email": "maya@bloomandbone.co",
             "business": "Bloom & Bone", "details": "Shopify treat shop wants its own app.", "plan": "Shop App", "status": "won"],
            ["id": UUID().uuidString, "created_at": iso(daysAgo: 45), "name": "Jon Ruiz", "email": "jon@harborcoffee.com",
             "business": "Harbor Coffee", "details": "Order-ahead app for two cafes.", "plan": "Web App", "status": "won"],
            ["id": UUID().uuidString, "created_at": iso(daysAgo: 30), "name": "Rae Kim", "email": "rae@example.com",
             "business": "Kim Florals", "details": "Wanted a marketplace app.", "status": "lost"],
        ]
    }

    private static let checkpoints: [[String: Any]] = {
        [
            ["id": UUID().uuidString, "project_id": bloom, "sort": 0, "kind": "design", "title": "Home and product page designs",
             "detail": "Colors, fonts, layout, and what leads on the home screen.", "images": ["demo:home"], "due_date": day(11),
             "status": "approved", "sent_at": iso(daysAgo: 12), "decided_at": iso(daysAgo: 10), "decided_by": "maya@bloomandbone.co",
             "client_note": "Love it. Treats up top!"],
            ["id": reviewCheckpoint, "project_id": bloom, "sort": 1, "kind": "build", "title": "Your products in the app",
             "detail": "Every product, collection, and price is synced from your Shopify store. Check the treat pages and the new collection banner.",
             "images": ["demo:home", "demo:product"], "due_date": day(-1), "status": "needs_review", "sent_at": iso(daysAgo: 1)],
            ["id": UUID().uuidString, "project_id": bloom, "sort": 2, "kind": "testflight", "title": "Test build on your phone",
             "detail": "Install it from TestFlight, place a test order, try every screen.", "images": [], "due_date": day(-9), "status": "upcoming"],
            ["id": UUID().uuidString, "project_id": bloom, "sort": 3, "kind": "review", "title": "App Store review", "images": [], "due_date": day(-17), "status": "upcoming"],
            ["id": UUID().uuidString, "project_id": bloom, "sort": 4, "kind": "launch", "title": "Launch", "images": [], "due_date": day(-24), "status": "upcoming"],
            ["id": UUID().uuidString, "project_id": harbor, "sort": 0, "kind": "testflight", "title": "Working preview", "images": [],
             "due_date": day(5), "status": "changes", "sent_at": iso(daysAgo: 6), "decided_at": iso(daysAgo: 0.3), "decided_by": "jon@harborcoffee.com",
             "client_note": "Can the order-ahead button be bigger? And add oat milk."],
            ["id": UUID().uuidString, "project_id": harbor, "sort": 1, "kind": "launch", "title": "Launch on your domain", "images": [], "due_date": day(-3), "status": "upcoming"],
        ]
    }()

    private static let changes: [[String: Any]] = {
        [
            ["id": quotedChange, "project_id": bloom, "created_at": iso(daysAgo: 2), "kind": "feature", "title": "Rewards page for repeat buyers",
             "detail": "Show points and a free treat after 5 orders.", "size": "medium", "price": 1000, "days": 5, "status": "quoted",
             "quoted_at": iso(daysAgo: 1), "requested_by": "maya@bloomandbone.co"],
            ["id": tweakChange, "project_id": bloom, "created_at": iso(daysAgo: 8), "kind": "tweak", "title": "Swap the home banner photo",
             "detail": "Use the new spring photo of Biscuit with the treat jar instead of the winter one.",
             "size": "small", "price": 0, "status": "done", "quoted_at": iso(daysAgo: 7.8), "decided_at": iso(daysAgo: 7.8),
             "requested_by": "maya@bloomandbone.co"],
            ["id": UUID().uuidString, "project_id": sol, "created_at": iso(daysAgo: 0.5), "kind": "screen", "title": "Class schedule page",
             "detail": "A weekly schedule with a Book button for each class.", "status": "requested", "requested_by": "ana@solstudio.co"],
        ]
    }()

    private static let charges: [[String: Any]] = {
        [["id": UUID().uuidString, "project_id": sol, "created_at": iso(daysAgo: 30), "kind": "extra", "label": "Extra: Instructor bios",
          "unlocks": "Pays for: Instructor bios", "amount": 500, "due_date": day(23), "paid_at": iso(daysAgo: 24)]]
    }()

    private static let meetings: [[String: Any]] = {
        [
            ["id": UUID().uuidString, "project_id": bloom, "client_email": "maya@bloomandbone.co", "client_name": "Maya Chen",
             "starts_at": at(days: 2, hour: 11), "minutes": 30, "topic": "Walk through the product pages", "place": "facetime",
             "status": "confirmed", "record_ok": true],
            ["id": kickoffMeeting, "project_id": bloom, "client_email": "maya@bloomandbone.co", "client_name": "Maya Chen",
             "starts_at": at(days: -18, hour: 14), "minutes": 45, "topic": "Kickoff", "place": "meet", "status": "done", "record_ok": true,
             "consent_at": at(days: -18, hour: 14), "shared_at": iso(daysAgo: 17.8),
             "summary": "Kicked off the Bloom & Bone Shop App. Maya wants the app to feel like the boutique: warm, simple, treats first.",
             "decisions": "• Treat collection leads the home screen\n• Launch before Valentine's Day\n• Rewards come later as an extra",
             "actions": "• Maya: upload logo files and product photos\n• Maya: start the Apple Developer enrollment\n• Studio: send home and product designs by Friday",
             "transcript": "(sample transcript)"],
            ["id": UUID().uuidString, "project_id": harbor, "client_email": "jon@harborcoffee.com", "client_name": "Jon Ruiz",
             "starts_at": at(days: 1, hour: 15), "minutes": 15, "topic": "Preview changes", "place": "phone", "status": "confirmed", "record_ok": false],
        ]
    }()

    private static let leadMessages: [[String: Any]] = {
        [["id": UUID().uuidString, "request_id": pawsRequest, "created_at": iso(daysAgo: 0.1), "from_studio": false,
          "sender_email": "leah@pawsandpine.com", "body": "Hi! Do you also do the App Store listing, or do I need to?"]]
    }()

    static let pawsRequest = "55555555-5555-4555-8555-555555555555"
    static let reviewCheckpoint = "66666666-6666-4666-8666-666666666666"
    static let quotedChange = "77777777-7777-4777-8777-777777777777"
    static let kickoffMeeting = "88888888-8888-4888-8888-888888888888"
    static let tweakChange = "99999999-9999-4999-8999-999999999999"

    /// `-screen checkpoint|change|plan|payments|calls|meeting|book|explain` opens that screen in the project room (Debug only).
    static var screen: String? {
        #if DEBUG
        return UserDefaults.standard.string(forKey: "screen")
        #else
        return nil
        #endif
    }
    static var screenDest: RoomDest? {
        switch screen {
        case "checkpoint": return .checkpoint(UUID(uuidString: reviewCheckpoint)!)
        case "checkpoints": return .checkpoints
        case "change": return .change(UUID(uuidString: quotedChange)!)
        case "tweak": return .change(UUID(uuidString: tweakChange)!)
        case "team": return .team
        case "changes": return .changes
        case "plan", "explain": return .plan
        case "payments": return .payments
        case "calls", "book": return .calls
        case "meeting": return .meeting(UUID(uuidString: kickoffMeeting)!)
        default: return nil
        }
    }

    // MARK: In-memory tables

    static var db: [String: [[String: Any]]] = [:]

    // MARK: Studios (studios.sql)

    static let house = "00000000-0000-4000-8000-000000000001"
    static let pine = "55555555-5555-4555-8555-555555555555"
    static let pineOwner = "sam@pineandpixel.co"
    #if DEBUG
    /// `-studio pine` shows the studio side as Sam at Pine & Pixel, a sample agency using The Developist.
    static let asPine = UserDefaults.standard.string(forKey: "studio") == "pine"
    #else
    static let asPine = false
    #endif
    private static var studioUser: String { asPine ? pineOwner : studioEmail }

    private static var houseStudio: [String: Any] {
        ["id": house, "slug": "thedevelopist", "name": "The Developist", "tagline": "Custom apps for small businesses", "accent": "#0B0B0B",
         "reply_email": studioEmail, "website": "https://thedevelopist.com", "hourly": 95, "plan": "house", "fee_bps": 0,
         "availability": settingsAvailability, "created_at": iso(daysAgo: 30)]
    }

    private static var pineStudio: [String: Any] {
        ["id": pine, "slug": "pine-pixel", "name": "Pine & Pixel", "tagline": "Apps for neighborhood shops", "accent": "#2F5D50",
         "reply_email": "hello@pineandpixel.co", "website": "https://pineandpixel.co", "hourly": 110, "plan": "studio", "fee_bps": 100,
         "packages": [
            ["name": "Starter App", "setup": 2000, "monthly": 59, "from": false, "timeline": "3 weeks",
             "blurb": "A simple app your regulars can book and order from.", "includes": ["Up to 6 screens", "Booking or ordering", "Hosting"]],
            ["name": "Shop App", "setup": 4200, "monthly": 189, "from": false, "timeline": "5 to 6 weeks",
             "blurb": "Your Shopify store as an iPhone app.", "includes": ["Shopify sync", "Push notifications", "App Store listing"]],
         ],
         "agreement": "Pine & Pixel builds the app described in the proposal. Half is due to start and half at launch. You own the app once it's paid in full.",
         "availability": settingsAvailability, "created_at": iso(daysAgo: 20)]
    }

    private static func studiosFor(_ who: String) -> [[String: Any]] {
        let ids = Set((db["developist_studio_staff"] ?? []).filter { text($0["email"]) == who }.map { text($0["studio_id"]) })
        return (db["developist_studios"] ?? []).filter { ids.contains(text($0["id"])) }
    }

    private static func seed() {
        guard db.isEmpty else { return }
        db = [
            "developist_projects": projects, "developist_tasks": tasks, "developist_messages": messages,
            "developist_requests": requests, "developist_checkpoints": checkpoints, "developist_changes": changes,
            "developist_charges": charges, "developist_meetings": meetings, "developist_lead_messages": leadMessages,
            "developist_settings": [["id": 1, "availability": settingsAvailability]],
            "developist_studios": [houseStudio, pineStudio],
            "developist_studio_staff": [
                ["id": UUID().uuidString, "studio_id": house, "email": studioEmail, "name": "Connie", "role": "owner", "created_at": iso(daysAgo: 1)],
                ["id": UUID().uuidString, "studio_id": pine, "email": pineOwner, "name": "Sam Okafor", "role": "owner", "created_at": iso(daysAgo: 1)],
                ["id": UUID().uuidString, "studio_id": pine, "email": "lee@pineandpixel.co", "name": "Lee Park", "role": "developer", "created_at": iso(daysAgo: 1)],
            ],
            "developist_members": [
                ["id": UUID().uuidString, "project_id": bloom, "email": staffEmail, "name": "Jess Rivera", "role": "staff",
                 "invited_by": clientEmail, "created_at": iso(daysAgo: 15)],
                ["id": UUID().uuidString, "project_id": bloom, "email": "tom@bloomandbone.co", "name": "Tom Chen", "role": "owner",
                 "invited_by": clientEmail, "created_at": iso(daysAgo: 14)],
            ],
        ]
        for t in API.studioTables { db[t] = db[t]?.map { r in var r = r; if r["studio_id"] == nil { r["studio_id"] = house }; return r } }
    }

    private static var settingsAvailability: [String: Any] {
        ["days": [2, 3, 4, 5], "start": "10:00", "end": "16:00", "slot": 30, "tz": TimeZone.current.identifier,
         "lead_hours": 24, "weeks": 3, "buffer": 15, "max_per_day": 3, "lengths": [15, 30, 45],
         "places": ["facetime", "phone", "meet"],
         "hours": [["day": 2, "start": "10:00", "end": "16:00"], ["day": 3, "start": "10:00", "end": "16:00"],
                   ["day": 4, "start": "12:00", "end": "18:00"], ["day": 5, "start": "09:30", "end": "12:30"]],
         "days_off": [day(-9), day(-10)]]
    }

    private static func text(_ v: Any?) -> String {
        switch v {
        case let s as String: return s.lowercased()
        case let b as Bool: return b ? "true" : "false"
        case nil, is NSNull: return "null"
        default: return "\(v!)".lowercased()
        }
    }

    /// PostgREST-style filters: `eq.x`, `is.null`, `neq.x`, `in.(a,b)`.
    private static func matches(_ row: [String: Any], _ query: [String: String]) -> Bool {
        for (key, raw) in query where !["select", "order", "limit"].contains(key) {
            let value = text(row[key])
            if raw.hasPrefix("eq.") { if value != String(raw.dropFirst(3)).lowercased() { return false } }
            else if raw.hasPrefix("neq.") { if value == String(raw.dropFirst(4)).lowercased() { return false } }
            else if raw == "is.null" { if value != "null" { return false } }
            else if raw == "not.is.null" { if value == "null" { return false } }
            else if raw.hasPrefix("in.(") {
                let set = raw.dropFirst(4).dropLast().split(separator: ",").map { $0.lowercased() }
                if !set.contains(value) { return false }
            }
        }
        return true
    }

    private static func sorted(_ list: [[String: Any]], _ order: String?) -> [[String: Any]] {
        guard let order, let first = order.split(separator: ",").first else { return list }
        let parts = first.split(separator: ".")
        let key = String(parts[0]); let desc = parts.count > 1 && parts[1] == "desc"
        return list.sorted { a, b in
            let x = text(a[key]), y = text(b[key])
            if let i = Double(x), let j = Double(y) { return desc ? i > j : i < j }
            return desc ? x > y : x < y
        }
    }

    static func rows(_ table: String, _ query: [String: String]) throws -> Data {
        seed()
        var list = (db[table] ?? []).filter { matches($0, query) }
        switch table {
        case "developist_projects" where role == "client":
            let mine = Set((db["developist_members"] ?? []).filter { text($0["email"]) == email }.map { text($0["project_id"]) })
            list = list.filter { text($0["client_email"]) == email || mine.contains(text($0["id"])) }
        case "developist_requests" where role == "client":
            list = list.filter { text($0["email"]) == clientEmail }
        case "developist_meetings" where role == "client":
            list = list.filter { text($0["client_email"]) == clientEmail }
        case "developist_members" where role == "client":
            let mine = Set((db["developist_projects"] ?? []).filter { text($0["client_email"]) == email }.map { text($0["id"]) })
                .union((db["developist_members"] ?? []).filter { text($0["email"]) == email }.map { text($0["project_id"]) })
            list = list.filter { mine.contains(text($0["project_id"])) }
        default: break
        }
        list = sorted(list, query["order"])
        return try JSONSerialization.data(withJSONObject: list)
    }

    @discardableResult
    static func insert(_ table: String, _ row: [String: Any]) throws -> Data {
        seed()
        var r = row
        if r["id"] == nil { r["id"] = UUID().uuidString.lowercased() }
        if r["created_at"] == nil { r["created_at"] = API.iso(Date()) }
        db[table, default: []].append(r)
        return try JSONSerialization.data(withJSONObject: [r])
    }

    static func update(_ table: String, _ query: [String: String], _ patch: [String: Any]) {
        seed()
        guard var list = db[table] else { return }
        for i in list.indices where matches(list[i], query) { list[i].merge(patch) { _, new in new } }
        db[table] = list
    }

    static func delete(_ table: String, _ query: [String: String]) {
        seed()
        db[table]?.removeAll { matches($0, query) }
    }

    private static func row(_ table: String, _ id: Any?) -> [String: Any]? {
        db[table]?.first { text($0["id"]) == text(id) }
    }

    /// The same rules as the database functions, run on the sample data.
    static func rpc(_ name: String, _ p: [String: Any]) throws -> Any {
        seed()
        let now = API.iso(Date())
        switch name {
        case "is_developist_admin": return role == "studio"
        case "developist_my_studios":
            return role == "studio" ? studiosFor(studioUser) : []
        case "developist_studio_public":
            let sl = text(p["sl"])
            return (db["developist_studios"] ?? []).filter { text($0["slug"]) == sl }.map { r in
                r.filter { ["id", "slug", "name", "tagline", "accent", "logo_path", "website", "packages", "addons", "hourly", "plan"].contains($0.key) }
            }
        case "developist_create_studio":
            let n = text(p["n"]).trimmed, sl = text(p["sl"])
            guard n.count >= 2 else { throw APIError(message: "Give your studio a name") }
            guard sl.count >= 3 else { throw APIError(message: "Pick a link name with at least 3 letters") }
            if (db["developist_studios"] ?? []).contains(where: { text($0["slug"]) == sl }) { throw APIError(message: "That link is taken. Try another.") }
            let id = UUID().uuidString.lowercased()
            try insert("developist_studios", ["id": id, "slug": sl, "name": n, "accent": "#0B0B0B", "plan": "starter", "fee_bps": 200,
                                              "hourly": 95, "availability": settingsAvailability])
            try insert("developist_studio_staff", ["studio_id": id, "email": studioUser, "role": "owner"])
            return id
        case "developist_invite_staff":
            let e = text(p["e"]).trimmed
            guard e.contains("@"), e.contains(".") else { throw APIError(message: "Enter an email address") }
            let sid = text(p["s"])
            let plan = text((db["developist_studios"] ?? []).first { text($0["id"]) == sid }?["plan"])
            let seats = StudioPlan(rawValue: plan)?.seats ?? 1
            let count = (db["developist_studio_staff"] ?? []).filter { text($0["studio_id"]) == sid }.count
            if count >= seats { throw APIError(message: "Your plan has \(seats) seat\(seats == 1 ? "" : "s"). Move up a plan to add more people.") }
            delete("developist_studio_staff", ["studio_id": "eq.\(sid)", "email": "eq.\(e)"])
            try insert("developist_studio_staff", ["studio_id": sid, "email": e, "name": (p["n"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? NSNull(),
                                                   "role": p["r"] ?? "developer"])
        case "developist_remove_staff":
            delete("developist_studio_staff", ["studio_id": "eq.\(text(p["s"]))", "email": "eq.\(text(p["e"]))"])
        case "developist_busy_for":
            return (db["developist_meetings"] ?? []).filter { text($0["status"]) == "confirmed" && text($0["studio_id"]) == text(p["s"]) }
                .map { ["starts_at": $0["starts_at"] ?? now, "minutes": $0["minutes"] ?? 30] }
        case "developist_decide_checkpoint":
            let ok = p["approve"] as? Bool ?? false
            let note = (p["note"] as? String ?? "").trimmed
            if !ok && note.isEmpty { throw APIError(message: "Tell us what to change.") }
            update("developist_checkpoints", ["id": "eq.\(text(p["c"]))"],
                   ["status": ok ? "approved" : "changes", "decided_at": now, "decided_by": email, "client_note": note.isEmpty ? NSNull() : note])
        case "developist_decide_change":
            let ok = p["approve"] as? Bool ?? false
            update("developist_changes", ["id": "eq.\(text(p["c"]))"], ["status": ok ? "approved" : "declined", "decided_at": now])
            if ok, let ch = row("developist_changes", p["c"]), let price = ch["price"] as? Int, price > 0 {
                try insert("developist_charges", ["project_id": ch["project_id"] ?? "", "kind": "extra", "label": "Extra: \(ch["title"] ?? "")",
                                                  "unlocks": "Pays for: \(ch["title"] ?? "")", "amount": price, "due_date": day(-7),
                                                  "change_id": ch["id"] ?? ""])
            }
        case "developist_request_change":
            let id = UUID().uuidString.lowercased()
            let kind = p["k"] as? String ?? "feature"
            if kind == "cancel" {
                update("developist_projects", ["id": "eq.\(text(p["p"]))"], ["plan_status": "cancel_requested", "plan_ends_on": day(-30)])
            }
            try insert("developist_changes", ["id": id, "project_id": text(p["p"]), "kind": kind, "title": p["t"] ?? "",
                                              "detail": p["d"] ?? NSNull(), "plan_name": p["plan"] ?? NSNull(), "requested_by": email,
                                              "status": kind == "cancel" ? "approved" : "requested"])
            return id
        case "developist_keep_plan":
            update("developist_projects", ["id": "eq.\(text(p["p"]))"], ["plan_status": "active", "plan_ends_on": NSNull()])
            update("developist_changes", ["project_id": "eq.\(text(p["p"]))", "kind": "eq.cancel", "status": "eq.approved"],
                   ["status": "withdrawn", "decided_at": now])
        case "developist_busy":
            return (db["developist_meetings"] ?? []).filter { text($0["status"]) == "confirmed" }
                .map { ["starts_at": $0["starts_at"] ?? now, "minutes": $0["minutes"] ?? 30] }
        case "developist_book_call":
            let id = UUID().uuidString.lowercased()
            let project = p["p"].flatMap { row("developist_projects", $0) }
            try insert("developist_meetings", ["id": id, "project_id": p["p"] ?? NSNull(), "request_id": p["r"] ?? NSNull(),
                                               "client_email": email, "client_name": project?["client_name"] ?? "Maya Chen",
                                               "starts_at": p["starts"] ?? now, "minutes": p["mins"] ?? 30, "topic": p["t"] ?? "",
                                               "place": p["pl"] ?? "facetime", "status": "confirmed", "record_ok": p["rec"] ?? false])
            return id
        case "developist_cancel_call":
            update("developist_meetings", ["id": "eq.\(text(p["m"]))"], ["status": "canceled"])
        case "developist_invite_member":
            let e = text(p["e"]).trimmed
            guard e.contains("@"), e.contains(".") else { throw APIError(message: "Enter an email address") }
            if (db["developist_members"] ?? []).filter({ text($0["project_id"]) == text(p["p"]) }).count >= 10 {
                throw APIError(message: "A project can have up to 10 teammates")
            }
            delete("developist_members", ["project_id": "eq.\(text(p["p"]))", "email": "eq.\(e)"])
            try insert("developist_members", ["project_id": text(p["p"]), "email": e, "name": (p["n"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? NSNull(),
                                              "role": p["r"] ?? "staff", "invited_by": email])
        case "developist_remove_member":
            delete("developist_members", ["project_id": "eq.\(text(p["p"]))", "email": "eq.\(text(p["e"]))"])
        case "developist_set_talk":
            update("developist_projects", ["id": "eq.\(text(p["p"]))"], ["talk": p["t"] ?? "either"])
        case "developist_toggle_task":
            let done = p["done"] as? Bool ?? false
            update("developist_tasks", ["id": "eq.\(text(p["t"]))"], ["done_at": done ? now : NSNull()])
        case "developist_sign_agreement":
            update("developist_projects", ["id": "eq.\(text(p["p"]))"],
                   ["agreement_signed_name": p["signed_name"] ?? "", "agreement_signed_at": now, "stage": "deposit"])
        default: break
        }
        return "ok"
    }

    /// Edge function stand-in: sends nothing; a call recording gets a sample summary.
    static func function(_ payload: [String: Any]) -> Data {
        if payload["action"] as? String == "summarize" {
            let s: [String: Any] = [
                "summary": "Walked through the product pages. Maya likes the layout and wants the treat collection to stay first. Checkout is next.",
                "decisions": "• Keep the treat collection at the top of home\n• Add a size guide to collar pages\n• Launch stays on track for Feb 2",
                "actions": "• Studio: add the size guide and send the updated build by Thursday\n• Maya: send three lifestyle photos for the home banner\n• Maya: approve the checkout checkpoint once it's up",
            ]
            return (try? JSONSerialization.data(withJSONObject: s)) ?? Data("{}".utf8)
        }
        return Data("{\"ok\":true}".utf8)
    }

    static var files: Data {
        let f: [[String: Any]] = [
            ["id": "f1", "name": "1733400000-bloom-logo.svg", "created_at": iso(daysAgo: 15), "metadata": ["size": 18_400, "mimetype": "image/svg+xml"]],
            ["id": "f2", "name": "1733400100-brand-colors.pdf", "created_at": iso(daysAgo: 15), "metadata": ["size": 220_000, "mimetype": "application/pdf"]],
            ["id": "f3", "name": "1733400200-treats-photo.jpg", "created_at": iso(daysAgo: 12), "metadata": ["size": 2_400_000, "mimetype": "image/jpeg"]],
        ]
        return (try? JSONSerialization.data(withJSONObject: f)) ?? Data("[]".utf8)
    }
}
