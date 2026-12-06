import Foundation
import Observation

/// Everything in one project room: the project, its checklist, messages and files.
@Observable
@MainActor
final class ProjectStore {
    var project: Project
    var tasks: [ProjectTask] = []
    var messages: [ProjectMessage] = []
    var files: [ProjectFile] = []
    var checkpoints: [Checkpoint] = []
    var changes: [ChangeRequest] = []
    var charges: [Charge] = []
    var meetings: [Meeting] = []
    var members: [Member] = []
    var loading = false
    var error: String?
    let studio: Bool

    init(project: Project, studio: Bool) {
        self.project = project
        self.studio = studio
    }

    var lastUpdate: Date? { messages.last { $0.fromStudio && $0.isUpdate }?.createdAt }
    var progress: ProjectProgress { ProjectProgress(project: project, tasks: tasks, lastUpdate: lastUpdate) }

    /// One tap for the client: asks the studio where things stand.
    func askForUpdate() async throws {
        try await send("Hi! Could I get a quick progress update when you have a minute?")
    }

    private var pid: String { "eq.\(project.id.uuidString.lowercased())" }

    func load() async {
        loading = true; defer { loading = false }
        do {
            async let p: [Project] = API.shared.select("developist_projects", ["id": pid])
            async let t: [ProjectTask] = API.shared.select("developist_tasks", ["project_id": pid, "order": "sort"])
            async let m: [ProjectMessage] = API.shared.select("developist_messages", ["project_id": pid, "order": "created_at"])
            async let f: [ProjectFile] = API.shared.listFiles(project: project.id)
            async let c: [Checkpoint] = API.shared.select("developist_checkpoints", ["project_id": pid, "order": "sort,created_at"])
            async let ch: [ChangeRequest] = API.shared.select("developist_changes", ["project_id": pid, "order": "created_at.desc"])
            async let cg: [Charge] = API.shared.select("developist_charges", ["project_id": pid, "order": "created_at"])
            async let mt: [Meeting] = API.shared.select("developist_meetings", ["project_id": pid, "order": "starts_at.desc"])
            let (pp, tt, mm) = try await (p, t, m)
            if let fresh = pp.first { project = fresh }
            tasks = tt; messages = mm
            files = (try? await f) ?? files
            checkpoints = (try? await c) ?? checkpoints
            changes = (try? await ch) ?? changes
            charges = (try? await cg) ?? charges
            meetings = (try? await mt) ?? meetings
            // Teams need teams.sql; until it's live this quietly stays empty.
            members = (try? await API.shared.select("developist_members", ["project_id": pid, "order": "created_at"])) ?? []
            if !studio { Reminders.schedule(for: self) }
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Tells the client by push that the studio did something.
    func notifyClient(_ event: String, _ detail: String = "") {
        guard studio else { return }
        Task {
            try? await API.shared.function("developist-request",
                                           ["action": "tell", "project_id": project.id.uuidString.lowercased(), "event": event, "detail": detail],
                                           auth: true)
        }
    }

    /// Lets the studio know by email and push that the client did something.
    func notifyStudio(_ event: String, _ detail: String = "") {
        guard !studio else { return }
        Task {
            try? await API.shared.function("developist-request",
                                           ["action": "notify", "project_id": project.id.uuidString.lowercased(), "event": event, "detail": detail],
                                           auth: true)
        }
    }

    // MARK: Team

    /// The person using the app, as a teammate (nil for the main client and the studio).
    var me: Member? { members.first { $0.email.lowercased() == (API.shared.email ?? "") } }
    var isMainClient: Bool { project.clientEmail.lowercased() == (API.shared.email ?? "") }
    /// Owners approve, sign, pay, and change the plan. Staff can do everything else.
    var canApprove: Bool { studio || isMainClient || (me?.isOwner ?? false) }
    var owners: [String] { [project.clientName] + members.filter(\.isOwner).map(\.display) }
    var talk: TalkPref { project.talk.flatMap(TalkPref.init) ?? .either }

    func invite(email: String, name: String, role: String) async throws {
        try await API.shared.rpcVoid("developist_invite_member", ["p": project.id.uuidString.lowercased(), "e": email, "n": name, "r": role])
        notifyStudio("team", "\(name.isEmpty ? email : name) joined as \(role)")
        await load()
    }

    func remove(_ m: Member) async throws {
        try await API.shared.rpcVoid("developist_remove_member", ["p": project.id.uuidString.lowercased(), "e": m.email])
        await load()
    }

    func setTalk(_ t: TalkPref) async throws {
        try await API.shared.rpcVoid("developist_set_talk", ["p": project.id.uuidString.lowercased(), "t": t.rawValue])
        project.talk = t.rawValue
        notifyStudio("talk", t.label)
        if !studio { UserDefaults.standard.set(t.rawValue, forKey: "developist.talk") }
    }

    // MARK: Client actions

    func sign(name: String) async throws {
        try await API.shared.rpcVoid("developist_sign_agreement", ["p": project.id.uuidString.lowercased(), "signed_name": name])
        notifyStudio("signed", name)
        await load()
    }

    func toggle(_ task: ProjectTask) async {
        let done = !task.isDone
        if let i = tasks.firstIndex(of: task) { tasks[i].doneAt = done ? Date() : nil }
        do {
            if studio {
                try await API.shared.update("developist_tasks", id: task.id, ["done_at": done ? API.iso(Date()) : NSNull()])
            } else {
                try await API.shared.rpcVoid("developist_toggle_task", ["t": task.id.uuidString.lowercased(), "done": done])
                if done { notifyStudio("task", task.title) }
            }
        } catch {
            self.error = error.localizedDescription
            await load()
        }
    }

    func send(_ text: String, update: Bool = false) async throws {
        let body = text.trimmed
        guard !body.isEmpty else { return }
        var row: [String: Any] = ["project_id": project.id.uuidString.lowercased(), "body": body,
                                  "sender_email": API.shared.email ?? ""]
        if studio { row["from_studio"] = true; row["kind"] = update ? "update" : "message" }
        let saved: ProjectMessage = try await API.shared.insert("developist_messages", row)
        messages.append(saved)
        notifyStudio("message", body)
        notifyClient(update ? "update" : "message", body)
    }

    func upload(_ data: Data, name: String, type: String) async throws {
        try await API.shared.upload(data, project: project.id, name: name, contentType: type)
        notifyStudio("files", name)
        files = (try? await API.shared.listFiles(project: project.id)) ?? files
    }

    // MARK: Studio actions

    func save(_ patch: [String: Any]) async throws {
        try await API.shared.update("developist_projects", id: project.id, patch)
        await load()
    }

    func addTask(_ title: String, owner: String, detail: String) async throws {
        try await API.shared.insertMany("developist_tasks", [[
            "project_id": project.id.uuidString.lowercased(), "title": title, "owner": owner,
            "detail": detail.trimmed.isEmpty ? NSNull() : detail.trimmed, "sort": tasks.count]])
        await load()
    }

    // MARK: What needs whom

    var needsClient: [NeedsItem] {
        var items: [NeedsItem] = []
        if project.agreementText != nil && project.agreementSignedAt == nil {
            items.append(NeedsItem(symbol: "signature", title: "Sign your agreement", detail: "So we can start", kind: .agreement))
        }
        if project.depositLink?.isEmpty == false && project.depositPaidAt == nil {
            items.append(NeedsItem(symbol: "creditcard", title: "Pay the deposit, \(Fmt.money(project.depositAmount))", detail: "Starts your build", kind: .payment))
        }
        if project.finalLink?.isEmpty == false && project.finalPaidAt == nil {
            items.append(NeedsItem(symbol: "creditcard", title: "Final payment, \(Fmt.money(project.finalAmount))", detail: "Unlocks launch and handoff", kind: .payment))
        }
        for c in charges where c.paidAt == nil && c.link?.isEmpty == false {
            items.append(NeedsItem(symbol: "creditcard", title: "\(c.label), \(Fmt.money(c.amount))", detail: c.due.map { "Due \(Day.label($0))" } ?? "Ready to pay", kind: .payment))
        }
        for cp in checkpoints where cp.needsClient {
            items.append(NeedsItem(symbol: cp.symbol, title: "Review: \(cp.title)", detail: cp.buildLink != nil ? "Try the test build, then approve" : "Approve or request changes", kind: .checkpoint(cp.id)))
        }
        for ch in changes where ch.status == "quoted" {
            items.append(NeedsItem(symbol: "plus.square.on.square", title: "Price ready: \(ch.title)", detail: "\(Fmt.money(ch.price))\(ch.days.map { ", adds \($0) days" } ?? "")", kind: .change(ch.id)))
        }
        // Staff can't sign, pay, or approve, so those stay off their list.
        if !canApprove { items.removeAll() }
        let open = tasks.filter { $0.isClient && !$0.isDone }
        if !open.isEmpty {
            items.append(NeedsItem(symbol: "checklist", title: open.count == 1 ? open[0].title : "\(open.count) checklist items", detail: "From your checklist", kind: .tasks))
        }
        return items
    }

    var studioOwes: [NeedsItem] {
        var items: [NeedsItem] = []
        for cp in checkpoints where cp.state == .approved || cp.state == .changes {
            if cp.decidedAt.map({ Date().timeIntervalSince($0) < 14 * 86_400 }) ?? false {
                items.append(NeedsItem(symbol: cp.state == .approved ? "checkmark.circle" : "arrow.uturn.backward.circle",
                                       title: "\(cp.title): \(cp.state.label.lowercased())", detail: cp.clientNote ?? "", kind: .checkpoint(cp.id)))
            }
        }
        for ch in changes where ch.status == "requested" {
            items.append(NeedsItem(symbol: "plus.square.on.square", title: "Price this: \(ch.title)", detail: ch.kindLabel, kind: .change(ch.id)))
        }
        if project.plan == .cancelRequested {
            items.append(NeedsItem(symbol: "xmark.circle", title: "Plan cancels \(project.planEnds.map(Fmt.day) ?? "soon")", detail: "Start the handoff", kind: .plan))
        }
        return items
    }

    var nextMeeting: Meeting? { meetings.filter(\.isUpcoming).min { $0.startsAt < $1.startsAt } }

    // MARK: Client actions (v2)

    func decide(_ cp: Checkpoint, approve: Bool, note: String) async throws {
        try await API.shared.rpcVoid("developist_decide_checkpoint", ["c": cp.id.uuidString.lowercased(), "approve": approve, "note": note])
        notifyStudio(approve ? "approved" : "changes", "\(cp.title)\(note.trimmed.isEmpty ? "" : ": " + note.trimmed)")
        await load()
    }

    func requestChange(kind: String, title: String, detail: String, plan: String? = nil) async throws {
        let _: String = try await API.shared.rpc("developist_request_change",
            ["p": project.id.uuidString.lowercased(), "k": kind, "t": title, "d": detail, "plan": plan ?? NSNull()])
        notifyStudio(kind == "cancel" ? "cancel" : "change", title)
        await load()
    }

    func decideChange(_ ch: ChangeRequest, approve: Bool) async throws {
        try await API.shared.rpcVoid("developist_decide_change", ["c": ch.id.uuidString.lowercased(), "approve": approve])
        notifyStudio(approve ? "change_ok" : "change_no", ch.title)
        await load()
    }

    func keepPlan() async throws {
        try await API.shared.rpcVoid("developist_keep_plan", ["p": project.id.uuidString.lowercased()])
        notifyStudio("kept_plan")
        await load()
    }

    // MARK: Studio actions (v2)

    func saveCheckpoint(_ cp: Checkpoint?, fields: [String: Any]) async throws {
        if let cp {
            try await API.shared.update("developist_checkpoints", id: cp.id, fields)
        } else {
            var row = fields
            row["project_id"] = project.id.uuidString.lowercased()
            row["sort"] = (checkpoints.map(\.sort).max() ?? -1) + 1
            try await API.shared.insertMany("developist_checkpoints", [row])
        }
        if (fields["status"] as? String) == "needs_review" { notifyClient("review", fields["title"] as? String ?? cp?.title ?? "") }
        await load()
    }

    func deleteCheckpoint(_ cp: Checkpoint) async throws {
        try await API.shared.delete("developist_checkpoints", id: cp.id)
        await load()
    }

    func quote(_ ch: ChangeRequest, size: String, price: Int, days: Int?, monthly: Int?, covered: Bool, note: String) async throws {
        var patch: [String: Any] = ["size": size, "price": price, "days": days ?? NSNull(), "monthly": monthly ?? NSNull(),
                                    "quoted_at": API.iso(Date()), "status": covered ? "approved" : "quoted"]
        if covered { patch["decided_at"] = API.iso(Date()); patch["price"] = 0 }
        if !note.trimmed.isEmpty { patch["detail"] = ((ch.detail ?? "") + "\n\nStudio: " + note.trimmed).trimmed }
        try await API.shared.update("developist_changes", id: ch.id, patch)
        notifyClient(covered ? "covered" : "quote", ch.title)
        await load()
    }

    func setChange(_ ch: ChangeRequest, status: String) async throws {
        try await API.shared.update("developist_changes", id: ch.id, ["status": status])
        await load()
    }

    func addCharge(label: String, unlocks: String, amount: Int, due: Date?, link: String, kind: String = "extra") async throws {
        try await API.shared.insertMany("developist_charges", [[
            "project_id": project.id.uuidString.lowercased(), "kind": kind, "label": label, "unlocks": unlocks.trimmed.isEmpty ? NSNull() : unlocks.trimmed,
            "amount": amount, "due_date": due.map(Day.string) ?? NSNull(), "link": link.trimmed.isEmpty ? NSNull() : link.trimmed]])
        if !link.trimmed.isEmpty { notifyClient("payment", label) }
        await load()
    }

    func updateCharge(_ c: Charge, _ patch: [String: Any]) async throws {
        try await API.shared.update("developist_charges", id: c.id, patch)
        await load()
    }

    func setHandoff(_ key: String, done: Bool) async throws {
        var h = project.handoff ?? [:]
        if done { h[key] = Day.string(Date()) } else { h.removeValue(forKey: key) }
        var patch: [String: Any] = ["handoff": h]
        let allDone = Handoff.steps.allSatisfy { h[$0.key] != nil }
        if allDone && project.handoffDoneAt == nil {
            patch["handoff_done_at"] = API.iso(Date())
            patch["warranty_until"] = Day.string(Date().addingTimeInterval(30 * 86_400))
        }
        try await API.shared.update("developist_projects", id: project.id, patch)
        if allDone { notifyClient("handoff") }
        await load()
    }
}

/// Something waiting on someone, shown at the top of a project.
struct NeedsItem: Identifiable, Hashable {
    enum Kind: Hashable { case agreement, payment, checkpoint(UUID), change(UUID), tasks, plan }
    var id: String { title + detail }
    let symbol: String
    let title: String
    let detail: String
    let kind: Kind
}

/// The handoff checklist.
enum Handoff {
    struct Step: Identifiable { var id: String { key }; let key: String; let title: String; let detail: String }
    static let steps: [Step] = [
        Step(key: "paid", title: "Final payment cleared", detail: "Handoff starts once everything is paid."),
        Step(key: "code", title: "Code moved to the client's GitHub", detail: "Transfer the repository, then confirm they can open it."),
        Step(key: "apple", title: "App is under the client's Apple account", detail: "Confirm the listing, certificates, and that they're Account Holder."),
        Step(key: "logins", title: "Logins shared in a password manager", detail: "Shopify, domain, database, email. Never in chat."),
        Step(key: "video", title: "Walkthrough video sent", detail: "How to update content, read reports, and get help."),
        Step(key: "warranty", title: "30-day bug warranty started", detail: "Then the monthly plan takes over, if they're on one."),
    ]
}
