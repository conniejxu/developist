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
            let (pp, tt, mm) = try await (p, t, m)
            if let fresh = pp.first { project = fresh }
            tasks = tt; messages = mm
            files = (try? await f) ?? files
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Lets the studio know by email (and push, once set up) that the client did something.
    private func notifyStudio(_ event: String, _ detail: String = "") {
        guard !studio else { return }
        Task {
            try? await API.shared.function("developist-request",
                                           ["action": "notify", "project_id": project.id.uuidString.lowercased(), "event": event, "detail": detail],
                                           auth: true)
        }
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
}
