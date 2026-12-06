import Foundation

/// Sample data for screenshots and App Review previews. Debug builds only, and only when launched with
/// `-demo client` or `-demo studio` (optionally `-tab explore|estimate|project|requests|projects|account`).
/// Release builds never read these arguments or show this data.
enum Demo {
    #if DEBUG
    static let role: String? = UserDefaults.standard.string(forKey: "demo")
    #else
    static let role: String? = nil
    #endif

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
             "start_date": day(18), "due_date": day(-24), "plan_status": "none"],
            ["id": harbor, "created_at": iso(daysAgo: 40), "updated_at": iso(daysAgo: 9), "client_name": "Jon Ruiz",
             "client_email": "jon@harborcoffee.com", "business": "Harbor Coffee", "package": "Web App",
             "timeline": "2 to 3 weeks", "quote_setup": 1500, "quote_monthly": 49, "stage": "testing",
             "agreement_signed_name": "Jon Ruiz", "agreement_signed_at": iso(daysAgo: 35), "deposit_paid_at": iso(daysAgo: 34),
             "final_link": "https://buy.stripe.com/test", "start_date": day(33), "due_date": day(-3)],
            ["id": kettle, "created_at": iso(daysAgo: 6), "updated_at": iso(daysAgo: 2), "client_name": "Priya Nair",
             "client_email": "priya@kettleandclay.com", "business": "Kettle & Clay", "package": "Custom App",
             "timeline": "6 to 10 weeks", "quote_setup": 7500, "quote_monthly": 249, "stage": "agreement",
             "agreement_text": "(sample)"],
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
             "details": "We sell handmade dog collars on Shopify and want our own app with rewards for repeat buyers.",
             "plan": "Shop App", "budget": "$3,500 to $7,500", "timeline": "In 1 to 2 months", "status": "new"],
            ["id": UUID().uuidString, "created_at": iso(daysAgo: 2), "name": "Sam Ortiz", "email": "sam@ortizcuts.com",
             "business": "Ortiz Cuts", "business_type": "Studio, salon, or service business", "wants": ["Booking or scheduling"],
             "details": "Barbershop with 4 chairs. Need online booking and a loyalty card.", "plan": "Web App",
             "status": "call", "follow_up": String(iso(daysAgo: -1).prefix(10))],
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
            ["id": UUID().uuidString, "project_id": bloom, "created_at": iso(daysAgo: 8), "kind": "tweak", "title": "Swap the home banner photo",
             "size": "small", "price": 0, "status": "done", "requested_by": "maya@bloomandbone.co"],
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
        case "changes": return .changes
        case "plan", "explain": return .plan
        case "payments": return .payments
        case "calls", "book": return .calls
        case "meeting": return .meeting(UUID(uuidString: kickoffMeeting)!)
        default: return nil
        }
    }

    static func rows(_ table: String, _ query: [String: String]) throws -> Data {
        var list: [[String: Any]]
        switch table {
        case "developist_projects":
            list = projects
            if role == "client" { list = list.filter { ($0["client_email"] as? String) == "maya@bloomandbone.co" } }
        case "developist_tasks": list = tasks
        case "developist_messages": list = messages
            if query["kind"] == "eq.update" { list = Array(list.filter { ($0["kind"] as? String) == "update" }.reversed()) }
        case "developist_requests": list = requests
            if role == "client" { list = [] }
        case "developist_checkpoints": list = checkpoints
        case "developist_changes": list = changes
        case "developist_charges": list = charges
        case "developist_meetings": list = meetings
        case "developist_lead_messages": list = leadMessages
        case "developist_settings": list = [["id": 1, "availability": ["days": [2, 3, 4], "start": "10:00", "end": "16:00", "slot": 30,
                                                                     "tz": TimeZone.current.identifier, "lead_hours": 24, "weeks": 3]]]
        default: list = []
        }
        if let pid = query["project_id"]?.replacingOccurrences(of: "eq.", with: "") {
            list = list.filter { ($0["project_id"] as? String)?.lowercased() == pid }
        }
        if let rid = query["request_id"]?.replacingOccurrences(of: "eq.", with: "") {
            list = list.filter { ($0["request_id"] as? String)?.lowercased() == rid }
        }
        if let id = query["id"]?.replacingOccurrences(of: "eq.", with: "") {
            list = list.filter { "\($0["id"] ?? "")".lowercased() == id }
        }
        return try JSONSerialization.data(withJSONObject: list)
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
