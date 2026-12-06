import Foundation

/// Mirrors developist_projects (backend/portal.sql).
struct Project: Codable, Identifiable, Hashable {
    let id: UUID
    var studioId: UUID? = nil
    var createdAt: Date?
    var updatedAt: Date?
    var requestId: UUID?
    var clientName: String
    var clientEmail: String
    var business: String
    var package: String?
    var scope: String?
    var timeline: String?
    var quoteSetup: Int?
    var quoteMonthly: Int?
    var founding: Bool?
    var stage: String
    var agreementVersion: String?
    var agreementText: String?
    var agreementSignedName: String?
    var agreementSignedAt: Date?
    var depositLink: String?
    var finalLink: String?
    var monthlyLink: String?
    var depositPaidAt: Date?
    var finalPaidAt: Date?
    var monthlyStartedAt: Date?
    var testLink: String?
    var liveLink: String?
    var nextStep: String?
    var startDate: String?
    var dueDate: String?
    var rush: Bool?
    var planStatus: String?
    var planEndsOn: String?
    var minimumUntil: String?
    var tweakMinutes: Int?
    var handoff: [String: String]?
    var handoffDoneAt: Date?
    var warrantyUntil: String?
    var talk: String?

    var due: Date? { dueDate.flatMap(Day.parse) }
    var started: Date? { startDate.flatMap(Day.parse) }
    var plan: PlanStatus { PlanStatus(rawValue: planStatus ?? "none") ?? .none }
    var planEnds: Date? { planEndsOn.flatMap(Day.parse) }
    var minimumEnds: Date? { minimumUntil.flatMap(Day.parse) }

    var stageInfo: Stage { Stage(rawValue: stage) ?? .proposal }
    var depositAmount: Int { Int(((Double(quoteSetup ?? 0)) / 2).rounded()) }
    var finalAmount: Int { (quoteSetup ?? 0) - depositAmount }
}

enum Stage: String, CaseIterable, Identifiable {
    case proposal, agreement, deposit, onboarding, building, testing, launched, paused, closed
    var id: String { rawValue }
    var label: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
    /// The path a project moves along, for the progress bar.
    static let path: [Stage] = [.proposal, .agreement, .deposit, .onboarding, .building, .testing, .launched]
    var step: Int { Stage.path.firstIndex(of: self) ?? 0 }
    var isActive: Bool { self != .closed && self != .paused }
}

/// developist_tasks
struct ProjectTask: Codable, Identifiable, Hashable {
    let id: UUID
    var projectId: UUID
    var sort: Int
    var owner: String
    var title: String
    var detail: String?
    var doneAt: Date?
    var isDone: Bool { doneAt != nil }
    var isClient: Bool { owner == "client" }
}

/// developist_messages
struct ProjectMessage: Codable, Identifiable, Hashable {
    let id: UUID
    var projectId: UUID
    var createdAt: Date?
    var fromStudio: Bool
    var kind: String
    var senderEmail: String?
    var body: String
    var isUpdate: Bool { kind == "update" }
}

/// A file in the private storage bucket.
struct ProjectFile: Codable, Identifiable, Hashable {
    var id: String?
    var name: String
    var createdAt: Date?
    var metadata: Meta?
    struct Meta: Codable, Hashable { var size: Int?; var mimetype: String? }

    /// Uploads are saved as "<timestamp>-<name>"; show just the name.
    var displayName: String {
        let parts = name.split(separator: "-", maxSplits: 1)
        if parts.count == 2, Int(parts[0]) != nil { return String(parts[1]) }
        return name
    }
    var sizeText: String {
        guard let s = metadata?.size else { return "" }
        return ByteCountFormatter.string(fromByteCount: Int64(s), countStyle: .file)
    }
    var symbol: String {
        let mime = metadata?.mimetype ?? ""
        if mime.hasPrefix("image/") { return "photo" }
        if mime.contains("pdf") { return "doc.richtext" }
        if mime.contains("zip") { return "doc.zipper" }
        return "doc"
    }
}

/// developist_requests (studio only).
struct AppRequest: Codable, Identifiable, Hashable {
    let id: UUID
    var studioId: UUID? = nil
    var createdAt: Date?
    var name: String
    var email: String
    var business: String?
    var website: String?
    var businessType: String?
    var wants: [String]?
    var details: String
    var plan: String?
    var budget: String?
    var timeline: String?
    var heard: String?
    var status: String
    var package: String?
    var quoteSetup: Int?
    var quoteMonthly: Int?
    var notes: String?
    var followUp: String?
    var talk: String?

    var title: String { (business?.isEmpty == false ? business : nil) ?? name }
    var isOpen: Bool { !["won", "lost", "spam"].contains(status) }
}

enum RequestStatus: String, CaseIterable, Identifiable {
    case new, replied, call, quoted, won, lost, spam
    var id: String { rawValue }
    var label: String {
        switch self {
        case .new: "New"; case .replied: "Replied"; case .call: "Talking"; case .quoted: "Quoted"
        case .won: "Won"; case .lost: "Lost"; case .spam: "Spam"
        }
    }
    /// What the stage means, in one line.
    var meaning: String {
        switch self {
        case .new: "Just came in. Nobody has answered yet."
        case .replied: "You've answered once. Waiting to hear back."
        case .call: "You're working out the details, by message or on a call."
        case .quoted: "They have a price. Waiting for a yes."
        case .won: "They said yes and the project has started."
        case .lost: "They passed or went quiet. Kept for your records."
        case .spam: "Not a real request. Hidden everywhere."
        }
    }
    /// What the client sees on their side.
    var clientSees: String {
        switch self {
        case .new: "\"We got it\""
        case .replied, .call: "\"Talking it through\""
        case .quoted: "Your quote, with a note to reply to go ahead"
        case .won: "\"Project started\" and their project room"
        case .lost: "\"Talking it through\" (nothing changes for them)"
        case .spam: "Nothing new"
        }
    }
    /// Where it shows up for you.
    var listEffect: String {
        switch self {
        case .new: "Open list, and Today as a new request"
        case .replied, .call, .quoted: "Open list. Today only when they write or a follow-up is due"
        case .won: "Won list. The project lives under Projects"
        case .lost: "All list only. Counts toward your win rate"
        case .spam: "Nowhere. Not counted in your win rate"
        }
    }
    /// The next thing to do from this stage.
    var nextStep: String {
        switch self {
        case .new: "Reply in the chat below. It moves to Replied on its own."
        case .replied: "If you're talking it over, set Talking. Set a follow-up so it doesn't go cold."
        case .call: "When you know the scope, build the quote below and send it."
        case .quoted: "Follow up in 3 days if you haven't heard. When they say yes, tap Start project."
        case .won: "Everything happens in the project room now."
        case .lost: "Nothing to do. You can reopen it by picking another stage."
        case .spam: "Nothing to do."
        }
    }
}

/// How a client likes to talk: messages only, calls, or either.
enum TalkPref: String, CaseIterable, Identifiable {
    case messages, either, calls
    var id: String { rawValue }
    var label: String {
        switch self {
        case .messages: "Messages only"
        case .either: "Either is fine"
        case .calls: "I like a quick call"
        }
    }
    var detail: String {
        switch self {
        case .messages: "Everything in writing, here in the app. No calls, ever."
        case .either: "Mostly messages, with a call when it saves time."
        case .calls: "Talk things through on FaceTime, phone, or Meet."
        }
    }
    var badge: String? { self == .messages ? "Prefers messages" : self == .calls ? "Likes calls" : nil }
}

/// A teammate on a client's project.
struct Member: Codable, Identifiable, Hashable {
    let id: UUID
    var projectId: UUID
    var email: String
    var name: String?
    var role: String
    var createdAt: Date?
    var isOwner: Bool { role == "owner" }
    var display: String { (name?.isEmpty == false ? name : nil) ?? email }
}

/// Dates stored as plain days (yyyy-MM-dd).
enum Day {
    static func parse(_ s: String) -> Date? {
        let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current; f.dateFormat = "yyyy-MM-dd"
        return f.date(from: String(s.prefix(10)))
    }
    static func string(_ d: Date) -> String {
        let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current; f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }
    /// Whole days from today (negative when past).
    static func until(_ d: Date) -> Int {
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: d)).day ?? 0
    }
    static func label(_ d: Date) -> String {
        let n = until(d)
        switch n {
        case 0: return "today"
        case 1: return "tomorrow"
        case -1: return "yesterday"
        case 2...6: return d.formatted(.dateTime.weekday(.wide))
        case ..<0: return "\(-n) days ago"
        default: return d.formatted(.dateTime.month(.abbreviated).day())
        }
    }
}

enum PlanStatus: String {
    case none, active, cancelRequested = "cancel_requested", canceled, paused
}

/// developist_checkpoints: a milestone the client sees, with pictures or a test build.
struct Checkpoint: Codable, Identifiable, Hashable {
    let id: UUID
    var projectId: UUID
    var createdAt: Date?
    var sort: Int
    var kind: String
    var title: String
    var detail: String?
    var images: [String]
    var buildLink: String?
    var dueDate: String?
    var status: String
    var sentAt: Date?
    var decidedAt: Date?
    var decidedBy: String?
    var clientNote: String?

    var due: Date? { dueDate.flatMap(Day.parse) }
    var state: CheckpointState { CheckpointState(rawValue: status) ?? .upcoming }
    var needsClient: Bool { state == .needsReview }
    var symbol: String {
        switch kind {
        case "design": "paintpalette"
        case "build": "hammer"
        case "testflight": "iphone.gen3"
        case "review": "checkmark.shield"
        case "launch": "flag"
        default: "flag"
        }
    }
}

enum CheckpointState: String, CaseIterable, Identifiable {
    case upcoming, needsReview = "needs_review", approved, changes, done
    var id: String { rawValue }
    var label: String {
        switch self {
        case .upcoming: "Coming up"
        case .needsReview: "Ready for your review"
        case .approved: "Approved"
        case .changes: "Changes requested"
        case .done: "Done"
        }
    }
    var studioLabel: String { self == .needsReview ? "Waiting on client" : label }
}

/// developist_changes: extras, plan changes and cancellations.
struct ChangeRequest: Codable, Identifiable, Hashable {
    let id: UUID
    var projectId: UUID
    var createdAt: Date?
    var kind: String
    var title: String
    var detail: String?
    var size: String?
    var price: Int?
    var monthly: Int?
    var planName: String?
    var days: Int?
    var status: String
    var requestedBy: String?
    var quotedAt: Date?
    var decidedAt: Date?

    var isOpen: Bool { status == "requested" || status == "quoted" }
    var statusLabel: String {
        switch status {
        case "requested": "Waiting for a price"
        case "quoted": "Price ready to approve"
        case "approved": kind == "cancel" ? "Cancellation scheduled" : "Approved"
        case "declined": "Declined"
        case "done": "Done"
        case "withdrawn": "Withdrawn"
        default: status
        }
    }
    var kindLabel: String {
        switch kind {
        case "feature": "New feature"
        case "screen": "New screen"
        case "tweak": "Small tweak"
        case "plan": "Plan change"
        case "cancel": "Cancel plan"
        default: "Other"
        }
    }
}

/// developist_charges: approved extras, revenue share and other charges.
struct Charge: Codable, Identifiable, Hashable {
    let id: UUID
    var projectId: UUID
    var createdAt: Date?
    var kind: String
    var label: String
    var unlocks: String?
    var amount: Int
    var dueDate: String?
    var link: String?
    var paidAt: Date?
    var due: Date? { dueDate.flatMap(Day.parse) }
    var isLate: Bool { paidAt == nil && (due.map { Day.until($0) < 0 } ?? false) }
}

/// developist_meetings: a booked call and, after it, its notes.
struct Meeting: Codable, Identifiable, Hashable {
    let id: UUID
    var createdAt: Date?
    var projectId: UUID?
    var requestId: UUID?
    var clientEmail: String
    var clientName: String?
    var startsAt: Date
    var minutes: Int
    var topic: String?
    var place: String
    var link: String?
    var status: String
    var recordOk: Bool
    var consentAt: Date?
    var transcript: String?
    var summary: String?
    var decisions: String?
    var actions: String?
    var notes: String?
    var sharedAt: Date?

    var ends: Date { startsAt.addingTimeInterval(Double(minutes) * 60) }
    var isUpcoming: Bool { status == "confirmed" && ends > Date() }
    var hasNotes: Bool { [summary, notes, decisions, actions].contains { !($0 ?? "").trimmed.isEmpty } }
    var placeLabel: String {
        switch place {
        case "phone": "Phone call"
        case "meet": "Google Meet"
        case "in_person": "In person"
        default: "FaceTime"
        }
    }
    var placeSymbol: String {
        switch place {
        case "phone": "phone"
        case "meet": "video"
        case "in_person": "person.2"
        default: "video.circle"
        }
    }
}

/// developist_settings.availability
struct Availability: Codable, Hashable {
    var days: [Int]          // 1 = Sunday ... 7 = Saturday
    var start: String        // "10:00"
    var end: String          // "16:00"
    var slot: Int            // a call can start every n minutes
    var tz: String
    var leadHours: Int       // minimum notice
    var weeks: Int           // how far ahead
    // Added Dec 6 (all optional so older saved settings still load)
    var hours: [DayHours]? = nil      // hours per weekday; overrides days/start/end
    var buffer: Int? = nil            // minutes kept free before and after each call
    var maxPerDay: Int? = nil
    var lengths: [Int]? = nil         // call lengths clients can pick
    var places: [String]? = nil       // facetime, phone, meet, in_person
    var daysOff: [String]? = nil      // yyyy-MM-dd

    struct DayHours: Codable, Hashable { var day: Int; var start: String; var end: String }

    static let standard = Availability(days: [2, 3, 4], start: "10:00", end: "16:00", slot: 30, tz: "America/New_York", leadHours: 24, weeks: 3)

    static let allPlaces: [(String, String)] = [("facetime", "FaceTime"), ("phone", "Phone"), ("meet", "Google Meet"), ("in_person", "In person")]
    static let allLengths = [15, 30, 45, 60]

    var week: [DayHours] { hours ?? days.sorted().map { DayHours(day: $0, start: start, end: end) } }
    var bufferMinutes: Int { buffer ?? 0 }
    var dailyLimit: Int { maxPerDay ?? 0 }      // 0 = no limit
    var callLengths: [Int] { (lengths ?? Self.allLengths).sorted() }
    var meetPlaces: [String] { places ?? Self.allPlaces.map(\.0) }
    var timeZone: TimeZone { TimeZone(identifier: tz) ?? .current }

    /// The JSON saved in developist_settings.availability.
    var json: [String: Any] {
        let w = week
        return ["days": w.map(\.day), "start": w.first?.start ?? start, "end": w.first?.end ?? end, "slot": slot, "tz": tz,
                "lead_hours": leadHours, "weeks": weeks, "hours": w.map { ["day": $0.day, "start": $0.start, "end": $0.end] },
                "buffer": bufferMinutes, "max_per_day": dailyLimit, "lengths": callLengths, "places": meetPlaces,
                "days_off": (daysOff ?? []).sorted()]
    }

    /// Open start times, grouped by day, for a call of the given length. `busy` is (start, minutes) of booked calls.
    func openSlots(minutes: Int, busy: [(Date, Int)], now: Date = Date()) -> [(Date, [Date])] {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
        let earliest = now.addingTimeInterval(Double(leadHours) * 3600)
        let off = Set(daysOff ?? [])
        let dayKey = DateFormatter(); dayKey.dateFormat = "yyyy-MM-dd"; dayKey.timeZone = timeZone; dayKey.locale = Locale(identifier: "en_US_POSIX")
        let pad = Double(bufferMinutes) * 60
        func hm(_ s: String) -> (Int, Int) { let p = s.split(separator: ":").compactMap { Int($0) }; return (p.first ?? 10, p.count > 1 ? p[1] : 0) }
        var out: [(Date, [Date])] = []
        for offset in 0..<(weeks * 7) {
            guard let d = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: now)),
                  let h = week.first(where: { $0.day == cal.component(.weekday, from: d) }),
                  !off.contains(dayKey.string(from: d)) else { continue }
            let (sh, sm) = hm(h.start), (eh, em) = hm(h.end)
            guard let open = cal.date(bySettingHour: sh, minute: sm, second: 0, of: d),
                  let close = cal.date(bySettingHour: eh, minute: em, second: 0, of: d) else { continue }
            let booked = busy.filter { cal.isDate($0.0, inSameDayAs: d) }.count
            if dailyLimit > 0 && booked >= dailyLimit { continue }
            var slots: [Date] = []
            var t = open
            while t.addingTimeInterval(Double(minutes) * 60) <= close {
                let end = t.addingTimeInterval(Double(minutes) * 60)
                let clash = busy.contains { b in
                    b.0.addingTimeInterval(-pad) < end && b.0.addingTimeInterval(Double(b.1) * 60 + pad) > t
                }
                if t >= earliest && !clash { slots.append(t) }
                t = t.addingTimeInterval(Double(max(slot, 5)) * 60)
            }
            if !slots.isEmpty { out.append((d, slots)) }
        }
        return out
    }

    /// "Tue–Fri · 10 AM–4 PM ET"
    var summary: String {
        let w = week
        guard !w.isEmpty else { return "No booking days" }
        let names = Calendar.current.shortWeekdaySymbols
        let ds = w.map(\.day).sorted()
        let consecutive = ds.count > 2 && zip(ds, ds.dropFirst()).allSatisfy { $1 == $0 + 1 }
        let dayText = consecutive ? "\(names[ds.first! - 1])–\(names[ds.last! - 1])" : ds.map { names[$0 - 1] }.joined(separator: ", ")
        let same = Set(w.map { $0.start + $0.end }).count == 1
        let zone = timeZone.abbreviation() ?? tz
        return same ? "\(dayText) · \(Self.clock(w[0].start))–\(Self.clock(w[0].end)) \(zone)" : "\(dayText) · hours vary · \(zone)"
    }

    static func clock(_ s: String) -> String {
        let p = s.split(separator: ":").compactMap { Int($0) }
        let h = p.first ?? 0, m = p.count > 1 ? p[1] : 0
        let h12 = h % 12 == 0 ? 12 : h % 12
        return m == 0 ? "\(h12) \(h < 12 ? "AM" : "PM")" : String(format: "%d:%02d %@", h12, m, h < 12 ? "AM" : "PM")
    }
}

struct StudioSettings: Codable { var id: Int; var availability: Availability }

/// developist_lead_messages: chat before there's a project.
struct LeadMessage: Codable, Identifiable, Hashable {
    let id: UUID
    var requestId: UUID
    var createdAt: Date?
    var fromStudio: Bool
    var senderEmail: String?
    var body: String
}
