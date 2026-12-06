import Foundation

/// Mirrors developist_projects (backend/portal.sql).
struct Project: Codable, Identifiable, Hashable {
    let id: UUID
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

    var title: String { (business?.isEmpty == false ? business : nil) ?? name }
    var isOpen: Bool { !["won", "lost", "spam"].contains(status) }
}

enum RequestStatus: String, CaseIterable, Identifiable {
    case new, replied, call, quoted, won, lost, spam
    var id: String { rawValue }
    var label: String {
        switch self {
        case .new: "New"; case .replied: "Replied"; case .call: "Call booked"; case .quoted: "Quoted"
        case .won: "Won"; case .lost: "Lost"; case .spam: "Spam"
        }
    }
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
        case "launch": "sparkles"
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
    var slot: Int
    var tz: String
    var leadHours: Int
    var weeks: Int

    static let standard = Availability(days: [2, 3, 4], start: "10:00", end: "16:00", slot: 30, tz: "America/New_York", leadHours: 24, weeks: 3)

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
