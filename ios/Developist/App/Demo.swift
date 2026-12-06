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
        case "account": return .account
        default: return .explore
        }
        #else
        return .explore
        #endif
    }

    private static func iso(daysAgo: Double) -> String { API.iso(Date().addingTimeInterval(-daysAgo * 86_400)) }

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
             "deposit_link": "https://buy.stripe.com/test", "final_link": "", "deposit_paid_at": iso(daysAgo: 17),
             "test_link": "https://testflight.apple.com/", "next_step": "Review the product page designs we sent on Friday."],
            ["id": harbor, "created_at": iso(daysAgo: 40), "updated_at": iso(daysAgo: 9), "client_name": "Jon Ruiz",
             "client_email": "jon@harborcoffee.com", "business": "Harbor Coffee", "package": "Web App",
             "timeline": "2 to 3 weeks", "quote_setup": 1500, "quote_monthly": 49, "stage": "testing",
             "agreement_signed_name": "Jon Ruiz", "agreement_signed_at": iso(daysAgo: 35), "deposit_paid_at": iso(daysAgo: 34)],
            ["id": kettle, "created_at": iso(daysAgo: 6), "updated_at": iso(daysAgo: 2), "client_name": "Priya Nair",
             "client_email": "priya@kettleandclay.com", "business": "Kettle & Clay", "package": "Custom App",
             "timeline": "6 to 10 weeks", "quote_setup": 7500, "quote_monthly": 249, "stage": "agreement",
             "agreement_text": "(sample)"],
            ["id": sol, "created_at": iso(daysAgo: 90), "updated_at": iso(daysAgo: 20), "client_name": "Ana Silva",
             "client_email": "ana@solstudio.co", "business": "Sol Pilates", "package": "Web App", "quote_setup": 1500,
             "quote_monthly": 49, "stage": "launched", "deposit_paid_at": iso(daysAgo: 80), "final_paid_at": iso(daysAgo: 60),
             "monthly_started_at": iso(daysAgo: 60), "live_link": "https://thedevelopist.com"],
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
            ["id": UUID().uuidString, "created_at": iso(daysAgo: 0.2), "name": "Leah Park", "email": "leah@pawsandpine.com",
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
        ]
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
        default: list = []
        }
        if let pid = query["project_id"]?.replacingOccurrences(of: "eq.", with: "") {
            list = list.filter { ($0["project_id"] as? String)?.lowercased() == pid }
        }
        if let id = query["id"]?.replacingOccurrences(of: "eq.", with: "") {
            list = list.filter { ($0["id"] as? String)?.lowercased() == id }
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
