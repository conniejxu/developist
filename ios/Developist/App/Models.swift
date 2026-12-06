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
