import SwiftUI

/// A studio using The Developist: its branding, packages, prices, agreement and booking hours.
/// The house studio is The Developist itself. Until studios.sql is live, everything runs as the house studio.
struct Studio: Codable, Identifiable, Hashable {
    let id: UUID
    var slug: String
    var name: String
    var tagline: String?
    var accent: String
    var logoPath: String?
    var replyEmail: String?
    var website: String?
    var packages: [StudioPackage]?
    var addons: [StudioAddon]?
    var hourly: Int?
    var agreement: String?
    var availability: Availability?
    var plan: String
    var feeBps: Int?

    static let houseID = UUID(uuidString: "00000000-0000-4000-8000-000000000001")!
    var isHouse: Bool { id == Studio.houseID }

    static let house = Studio(id: houseID, slug: "thedevelopist", name: "The Developist", tagline: "Custom apps for small businesses",
                              accent: "#0B0B0B", logoPath: nil, replyEmail: "info@thedevelopist.com", website: "https://thedevelopist.com",
                              packages: nil, addons: nil, hourly: 95, agreement: nil, availability: nil, plan: "house", feeBps: 0)

    var accentColor: Color { Color(hexString: accent) ?? Theme.ink }
    var inviteLink: URL { URL(string: "https://thedevelopist.com/s/\(slug)")! }

    var planInfo: StudioPlan { StudioPlan(rawValue: plan) ?? .starter }
}

struct StudioPackage: Codable, Hashable, Identifiable {
    /// Stays the same while the name is edited, so text fields keep focus.
    var uid = UUID()
    var id: UUID { uid }
    var name: String
    var setup: Int
    var monthly: Int
    var from: Bool?
    var timeline: String
    var blurb: String?
    var includes: [String]?

    enum CodingKeys: String, CodingKey { case name, setup, monthly, from, timeline, blurb, includes }

    init(_ p: Catalog.Package) {
        name = p.name; setup = p.setup; monthly = p.monthly; from = p.fromPrice; timeline = p.timeline; blurb = p.blurb; includes = p.includes
    }
    init(name: String, setup: Int, monthly: Int, timeline: String) {
        self.name = name; self.setup = setup; self.monthly = monthly; self.timeline = timeline; from = false; blurb = nil; includes = []
    }

    var asPackage: Catalog.Package {
        Catalog.Package(name: name, setup: setup, monthly: monthly, fromPrice: from ?? false, timeline: timeline,
                        blurb: blurb ?? "", includes: includes ?? [], symbol: Catalog.defaultPackages.first { $0.name == name }?.symbol ?? "app")
    }
}

struct StudioAddon: Codable, Hashable, Identifiable {
    var id: String
    var label: String
    var note: String
}

enum StudioPlan: String, CaseIterable, Identifiable {
    case starter, studio, agency, house
    var id: String { rawValue }
    var label: String {
        switch self { case .starter: "Starter"; case .studio: "Studio"; case .agency: "Agency"; case .house: "House" }
    }
    var monthly: Int { switch self { case .starter: 0; case .studio: 29; case .agency: 79; case .house: 0 } }
    var feePercent: String { switch self { case .starter: "2%"; case .studio: "1%"; case .agency: "0.5%"; case .house: "none" } }
    var seats: Int { switch self { case .starter: 1; case .studio: 3; case .agency: 10; case .house: 50 } }
    var projects: String { self == .starter ? "1 active project" : "Unlimited projects" }
    var branding: String {
        switch self {
        case .starter: "Shows \"Powered by The Developist\""
        case .studio: "Your name, logo, colors, prices, agreement"
        case .agency: "Everything in Studio, your own web link, no badge"
        case .house: "The Developist"
        }
    }
}

struct StudioStaff: Codable, Identifiable, Hashable {
    let id: UUID
    var studioId: UUID
    var email: String
    var name: String?
    var role: String
    var isOwner: Bool { role == "owner" }
}

/// The studio the app is showing right now: the staff member's own studio, or the client's studio.
@Observable
@MainActor
final class Studios {
    static let shared = Studios()

    /// Studios this person works at (empty for clients).
    var mine: [Studio] = []
    /// The one in use. For clients, the studio of their project or request.
    var current: Studio = .house {
        didSet { Studios.apply(current); API.studioScope = scopeID?.uuidString.lowercased() }
    }
    /// True once the studios tables exist (studios.sql is live, or sample mode).
    var live = false

    /// Studio queries are narrowed to the current studio only when someone works at more than one.
    var scopeID: UUID? {
        // Sample mode has no database rules, so a sample studio other than the house is always narrowed.
        live && (mine.count > 1 || (Demo.role != nil && !current.isHouse && !mine.isEmpty)) ? current.id : nil
    }

    func load() async {
        do {
            let list: [Studio] = try await API.shared.rpc("developist_my_studios")
            live = true
            mine = list
            let saved = UserDefaults.standard.string(forKey: "developist.studio").flatMap(UUID.init)
            if let s = list.first(where: { $0.id == saved }) ?? list.first { current = s }
        } catch {
            live = false
            mine = []
        }
    }

    func reset() {
        mine = []; live = false; current = .house
    }

    func choose(_ s: Studio) {
        current = s
        UserDefaults.standard.set(s.id.uuidString, forKey: "developist.studio")
    }

    /// A client's studio, from their project or request.
    func useClientStudio(_ id: UUID?) async {
        guard let id, id != current.id else { return }
        if let s: [Studio] = try? await API.shared.select("developist_studios", ["id": "eq.\(id.uuidString.lowercased())"]), let first = s.first {
            current = first
        }
    }

    func refreshCurrent() async {
        guard live else { return }
        if let s: [Studio] = try? await API.shared.select("developist_studios", ["id": "eq.\(current.id.uuidString.lowercased())"]), let first = s.first {
            current = first
            if let i = mine.firstIndex(where: { $0.id == first.id }) { mine[i] = first }
        }
    }

    // MARK: Clients joining a studio by its link or code

    /// Looks up a studio by its link name (the part after thedevelopist.com/s/). Anyone can do this.
    func lookUp(_ code: String) async throws -> Studio {
        let slug = Studios.slug(from: code)
        guard slug.count >= 3 else { throw APIError(message: "Enter the studio's link or code.") }
        let rows: [Studio] = try await API.shared.rpc("developist_studio_public", ["sl": slug])
        guard let s = rows.first else { throw APIError(message: "No studio uses \"\(slug)\". Check the link with them.") }
        return s
    }

    /// A client picked a studio: new requests go to it and its prices show.
    func join(_ s: Studio) {
        current = s
        UserDefaults.standard.set(s.isHouse ? nil : s.slug, forKey: "developist.clientStudio")
    }

    func leaveClientStudio() {
        UserDefaults.standard.removeObject(forKey: "developist.clientStudio")
        current = .house
    }

    /// On launch, a client who joined a studio before sees it again.
    func restoreClientStudio() async {
        guard mine.isEmpty, let slug = UserDefaults.standard.string(forKey: "developist.clientStudio") else { return }
        if let s = try? await lookUp(slug) { current = s }
    }

    /// "thedevelopist.com/s/pine-pixel", "pine-pixel" or "Pine Pixel" all become "pine-pixel".
    static func slug(from text: String) -> String {
        var t = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let r = t.range(of: "/s/") { t = String(t[r.upperBound...]) }
        t = t.split(separator: "/").first.map(String.init) ?? t
        let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789-")
        let dashed = t.map { allowed.contains($0) ? $0 : "-" }
        return String(String(dashed).split(separator: "-").joined(separator: "-").prefix(40))
    }

    // MARK: Booking hours (the studio's own, or The Developist's settings row)

    var ownHours: Bool { live && !current.isHouse }

    func availability() async -> Availability? {
        if ownHours {
            await refreshCurrent()
            return current.availability
        }
        let s: [StudioSettings]? = try? await API.shared.select("developist_settings", ["id": "eq.1"])
        return s?.first?.availability
    }

    func saveAvailability(_ a: Availability) async throws {
        if ownHours {
            try await API.shared.update("developist_studios", id: current.id, ["availability": a.json])
            current.availability = a
            return
        }
        try await API.shared.updateWhere("developist_settings", ["id": "eq.1"], ["availability": a.json, "updated_at": API.iso(Date())])
        // Keep the house studio's copy in step once studios are live, since booking reads it.
        if live { try? await API.shared.update("developist_studios", id: Studio.houseID, ["availability": a.json]) }
    }

    struct Busy: Decodable { let startsAt: Date; let minutes: Int }

    func busy(from: String, to: String) async -> [Busy] {
        if live {
            return (try? await API.shared.rpc("developist_busy_for", ["s": current.id.uuidString.lowercased(), "from_ts": from, "to_ts": to])) ?? []
        }
        return (try? await API.shared.rpc("developist_busy", ["from_ts": from, "to_ts": to])) ?? []
    }

    /// Puts the studio's prices and color into the rest of the app.
    static func apply(_ s: Studio) {
        Catalog.custom = s.packages.flatMap { $0.isEmpty ? nil : $0.map(\.asPackage) }
        Catalog.hourly = s.hourly ?? 95
        Brand.name = s.name
        Brand.accent = s.accentColor
    }
}

/// The current studio's name and color, for the few places that show them.
enum Brand {
    static var name = "The Developist"
    static var accent: Color = Theme.ink
}

extension Color {
    init?(hexString: String) {
        let h = hexString.trimmingCharacters(in: CharacterSet(charactersIn: "# ")).uppercased()
        guard h.count == 6, let v = UInt32(h, radix: 16) else { return nil }
        self.init(hex: v)
    }

    /// "#RRGGBB" for saving.
    var hexString: String {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded()))
    }
}
