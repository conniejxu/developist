import SwiftUI
import PhotosUI

/// Where a tap in the project room goes.
enum RoomDest: Hashable {
    case checkpoints, checkpoint(UUID), changes, change(UUID), payments, proposal, checklist, plan, calls, meeting(UUID), handoff, team
}

/// "Needs you" at the top of the client's project, or "Back from the client" for the studio.
struct NeedsCard: View {
    let items: [NeedsItem]
    let studio: Bool

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Eyebrow(text: studio ? "Back from the client" : "Needs you")
                    Spacer()
                    Text("\(items.count)").font(Theme.sans(12, weight: .semibold)).foregroundStyle(Theme.linen)
                        .padding(.horizontal, 8).padding(.vertical, 2).background(studio ? Theme.ink : Theme.clay, in: Capsule())
                }
                ForEach(items) { item in
                    NavigationLink(value: dest(item.kind)) {
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 1.5).fill(studio ? Theme.ink : Theme.clay).frame(width: 3).padding(.vertical, 2)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title).font(Theme.sans(15, weight: .semibold)).multilineTextAlignment(.leading)
                                if !item.detail.isEmpty {
                                    Text(item.detail).font(Theme.sans(12)).foregroundStyle(Theme.graphite).lineLimit(2).multilineTextAlignment(.leading)
                                }
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.sand)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 4)
                        .foregroundStyle(Theme.ink)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if item != items.last { Divider().overlay(Theme.hairline) }
                }
            }
            .card()
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(studio ? Theme.hairline : Theme.clay.opacity(0.5), lineWidth: 1))
        }
    }

    private func dest(_ k: NeedsItem.Kind) -> RoomDest {
        switch k {
        case .agreement: .proposal
        case .payment: .payments
        case .checkpoint(let id): .checkpoint(id)
        case .change(let id): .change(id)
        case .tasks: .checklist
        case .plan: .plan
        }
    }
}

// MARK: Timeline

struct CheckpointsView: View {
    let store: ProjectStore
    @State private var editing: Checkpoint?
    @State private var adding = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    SectionTitle(upright: "", italic: "Checkpoints", size: 36)
                    InfoButton(topic: .checkpoints)
                }
                Text(store.studio ? "Send each step to the client with pictures or a test build. They approve it or ask for changes."
                                  : "Every step of your build. When one is ready, you'll get a notification to approve it or ask for changes.")
                    .font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                if store.checkpoints.isEmpty {
                    Text(store.studio ? "No checkpoints yet. Add the plan for this build." : "Your checkpoints will appear here once the build starts.")
                        .font(Theme.sans(14)).foregroundStyle(Theme.graphite).card()
                }
                VStack(spacing: 0) {
                    ForEach(Array(store.checkpoints.enumerated()), id: \.element.id) { i, cp in
                        NavigationLink(value: RoomDest.checkpoint(cp.id)) {
                            TimelineRow(cp: cp, studio: store.studio, first: i == 0, last: i == store.checkpoints.count - 1)
                        }.buttonStyle(.plain)
                    }
                }
                if store.studio {
                    Button { adding = true } label: { Label("Add a checkpoint", systemImage: "plus") }.buttonStyle(SecondaryButtonStyle())
                    if store.checkpoints.isEmpty {
                        Button("Add the usual steps for a \(store.project.package ?? "build")") { Task { await addTemplate() } }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                }
            }
            .padding(20)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $adding) { CheckpointEditor(store: store, checkpoint: nil) }
    }

    private func addTemplate() async {
        let start = store.project.started ?? Date()
        let weeks: [(String, String, String, Int)] = Catalog.checkpointTemplate(for: store.project.package)
        for (kind, title, detail, week) in weeks {
            let due = Calendar.current.date(byAdding: .day, value: week * 7, to: start) ?? start
            try? await store.saveCheckpoint(nil, fields: ["kind": kind, "title": title, "detail": detail, "due_date": Day.string(due)])
        }
    }
}

struct TimelineRow: View {
    let cp: Checkpoint
    let studio: Bool
    let first: Bool
    let last: Bool

    private var color: Color {
        switch cp.state {
        case .approved, .done: Theme.moss
        case .needsReview: studio ? Theme.ink : Theme.clay
        case .changes: Theme.clay
        case .upcoming: Theme.sand
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) {
                Rectangle().fill(first ? Color.clear : Theme.sand).frame(width: 2, height: 10)
                ZStack {
                    Circle().fill(cp.state == .upcoming ? Theme.card : color).frame(width: 30, height: 30)
                        .overlay(Circle().stroke(cp.state == .upcoming ? Theme.sand : .clear, lineWidth: 2))
                    Image(systemName: cp.state == .approved || cp.state == .done ? "checkmark" : cp.symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(cp.state == .upcoming ? Theme.graphite : Theme.linen)
                }
                Rectangle().fill(last ? Color.clear : Theme.sand).frame(width: 2).frame(maxHeight: .infinity)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(cp.title).font(Theme.sans(16, weight: .semibold))
                    Spacer()
                    if let due = cp.due, cp.state == .upcoming || cp.state == .needsReview {
                        Text(Day.label(due)).font(Theme.sans(12)).foregroundStyle(Day.until(due) < 0 && studio ? Theme.clay : Theme.graphite)
                    }
                }
                Text(studio ? cp.state.studioLabel : cp.state.label).font(Theme.sans(13, weight: .medium))
                    .foregroundStyle(cp.state == .upcoming ? Theme.graphite : color)
                if let note = cp.clientNote, cp.state == .changes {
                    Text("“\(note)”").font(Theme.sans(13)).foregroundStyle(Theme.graphite).lineLimit(2)
                }
                if !cp.images.isEmpty || cp.buildLink != nil {
                    HStack(spacing: 6) {
                        if !cp.images.isEmpty { Pill(text: "\(cp.images.count) picture\(cp.images.count == 1 ? "" : "s")", symbol: "photo") }
                        if cp.buildLink != nil { Pill(text: "Test build", symbol: "iphone.gen3") }
                    }
                }
            }
            .padding(.vertical, 10)
            .foregroundStyle(Theme.ink)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: One checkpoint

struct CheckpointDetailView: View {
    let store: ProjectStore
    let id: UUID
    @State private var note = ""
    @State private var asking = false
    @State private var busy = false
    @State private var error: String?
    @State private var editing = false
    @State private var done: String?

    private var cp: Checkpoint? { store.checkpoints.first { $0.id == id } }

    var body: some View {
        ScrollView {
            if let cp {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Eyebrow(text: store.studio ? cp.state.studioLabel : cp.state.label)
                        SectionTitle(upright: "", italic: cp.title, size: 34)
                        if let due = cp.due { Text("Target: \(Fmt.day(due))").font(Theme.sans(13)).foregroundStyle(Theme.graphite) }
                    }
                    if let d = cp.detail, !d.isEmpty { Text(d).font(Theme.sans(15)).card() }
                    if !cp.images.isEmpty { CheckpointGallery(paths: cp.images) }
                    if let link = cp.buildLink, let url = URL(string: link) {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Test build", systemImage: "iphone.gen3").font(Theme.sans(15, weight: .semibold))
                            Text("Opens TestFlight, Apple's app for trying builds before they're public. Install TestFlight first if you don't have it.")
                                .font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                            Link(destination: url) { Text("Try the test build") }.buttonStyle(PrimaryButtonStyle())
                        }.card()
                    }
                    if let at = cp.decidedAt {
                        VStack(alignment: .leading, spacing: 4) {
                            Label(cp.state == .approved ? "Approved \(Fmt.day(at))" : "Changes requested \(Fmt.day(at))",
                                  systemImage: cp.state == .approved ? "checkmark.seal" : "arrow.uturn.backward")
                                .font(Theme.sans(15, weight: .medium)).foregroundStyle(cp.state == .approved ? Theme.moss : Theme.clay)
                            if let by = cp.decidedBy { Text("by \(by)").font(Theme.sans(12)).foregroundStyle(Theme.graphite) }
                            if let n = cp.clientNote { Text(n).font(Theme.sans(14)).padding(.top, 4) }
                        }.card()
                    }
                    if let done { Label(done, systemImage: "paperplane").font(Theme.sans(14)).foregroundStyle(Theme.moss) }
                    if !store.studio && cp.needsClient { if store.canApprove { decision(cp) } else { OwnerOnlyNote(store: store, what: "approve this checkpoint") } }
                    if store.studio { studioActions(cp) }
                    if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
                }
                .padding(20)
            }
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { if store.studio { ToolbarItem(placement: .primaryAction) { Button("Edit") { editing = true } } } }
        .sheet(isPresented: $editing) { CheckpointEditor(store: store, checkpoint: cp) }
    }

    @ViewBuilder private func decision(_ cp: Checkpoint) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if asking {
                Field(label: "What should we change?", text: $note, prompt: "Be as specific as you like", axis: .vertical)
                Button(busy ? "Sending..." : "Send changes") { Task { await decide(cp, approve: false) } }
                    .buttonStyle(PrimaryButtonStyle()).disabled(note.trimmed.isEmpty || busy)
                Button("Back") { asking = false }.buttonStyle(SecondaryButtonStyle())
            } else {
                Button(busy ? "Approving..." : "Approve") { Task { await decide(cp, approve: true) } }
                    .buttonStyle(PrimaryButtonStyle(color: Theme.moss)).disabled(busy)
                Button("Request changes") { asking = true }.buttonStyle(SecondaryButtonStyle())
                Text("Your answer is saved with today's date, so we always build what you approved.")
                    .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
            }
        }
    }

    @ViewBuilder private func studioActions(_ cp: Checkpoint) -> some View {
        VStack(spacing: 10) {
            switch cp.state {
            case .upcoming, .changes:
                Button(cp.state == .changes ? "Send the updated version" : "Send to client for review") {
                    Task { await set(cp, ["status": "needs_review", "sent_at": API.iso(Date()), "decided_at": NSNull(), "client_note": NSNull()]) }
                }.buttonStyle(PrimaryButtonStyle())
                Button("Mark done without review") { Task { await set(cp, ["status": "done"]) } }.buttonStyle(SecondaryButtonStyle())
            case .needsReview:
                Text("Sent \(Fmt.ago(cp.sentAt)). They get reminders after 2 and 5 days.").font(Theme.sans(13)).foregroundStyle(Theme.graphite)
            case .approved, .done:
                EmptyView()
            }
        }
    }

    private func set(_ cp: Checkpoint, _ fields: [String: Any]) async {
        var f = fields; f["title"] = cp.title
        do { try await store.saveCheckpoint(cp, fields: f); done = fields["status"] as? String == "needs_review" ? "Sent. They'll get a notification." : nil }
        catch { self.error = error.localizedDescription }
    }

    private func decide(_ cp: Checkpoint, approve: Bool) async {
        busy = true; error = nil; defer { busy = false }
        do {
            try await store.decide(cp, approve: approve, note: note)
            done = approve ? "Approved. Thank you!" : "Sent. We'll update this checkpoint and let you know."
            asking = false; note = ""
        } catch { self.error = error.localizedDescription }
    }
}

/// Pictures stored privately, shown through short-lived links.
struct CheckpointGallery: View {
    let paths: [String]
    @State private var urls: [String: URL] = [:]
    @State private var open: URL?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(paths, id: \.self) { path in
                    Group {
                        if let url = urls[path] {
                            AsyncImage(url: url) { img in img.resizable().scaledToFill() } placeholder: { Theme.sand }
                        } else if path.hasPrefix("demo:") {
                            DemoScreen(name: String(path.dropFirst(5)))
                        } else {
                            Theme.sand.overlay(ProgressView())
                        }
                    }
                    .frame(width: 170, height: 340)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
                    .onTapGesture { open = urls[path] }
                }
            }
        }
        .task {
            for p in paths where !p.hasPrefix("demo:") && urls[p] == nil {
                if let u = try? await API.shared.signedURL(path: p) { urls[p] = u }
            }
        }
        .sheet(item: $open) { url in
            ZStack {
                Color.black.ignoresSafeArea()
                AsyncImage(url: url) { $0.resizable().scaledToFit() } placeholder: { ProgressView() }
            }
        }
    }
}

extension URL: @retroactive Identifiable { public var id: String { absoluteString } }

/// Sample screens for demo mode, drawn in code.
struct DemoScreen: View {
    let name: String
    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: name == "product" ? [Color(hex: 0xF6E9DF), Color(hex: 0xEED8C8)] : [Color(hex: 0xEAF0E6), Color(hex: 0xDCE6D6)],
                           startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 9) {
                Text(name == "product" ? "Peanut Butter Bites" : "New treats").font(Theme.serif(20))
                RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.7)).frame(height: 104)
                    .overlay(Image(systemName: "pawprint.fill").font(.system(size: 34)).foregroundStyle(Color(hex: 0xB9876A)))
                Text(name == "product" ? "$14 · 8 oz bag" : "Shop the collection").font(Theme.sans(11, weight: .medium))
                ForEach(0..<2, id: \.self) { _ in RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.6)).frame(height: 22) }
                Capsule().fill(Color(hex: 0x3B2A20)).frame(height: 30)
                    .overlay(Text(name == "product" ? "Add to bag" : "Shop now").font(Theme.sans(11, weight: .semibold)).foregroundStyle(.white))
            }
            .padding(14).padding(.top, 14)
        }
    }
}

// MARK: Studio editor

struct CheckpointEditor: View {
    let store: ProjectStore
    let checkpoint: Checkpoint?
    @Environment(\.dismiss) private var dismiss
    @State private var kind = "design"
    @State private var title = ""
    @State private var detail = ""
    @State private var buildLink = ""
    @State private var due: Date?
    @State private var images: [String] = []
    @State private var picks: [PhotosPickerItem] = []
    @State private var uploading = false
    @State private var error: String?
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Kind", selection: $kind) {
                        Text("Design").tag("design"); Text("Build").tag("build"); Text("Test build").tag("testflight")
                        Text("App Store review").tag("review"); Text("Launch").tag("launch"); Text("Other").tag("other")
                    }
                    TextField("Title", text: $title)
                    TextField("What's in it, what to look for", text: $detail, axis: .vertical).lineLimit(3...10)
                    if let d = due {
                        DatePicker("Target date", selection: Binding(get: { d }, set: { due = $0 }), displayedComponents: .date)
                    } else {
                        Button("Add a target date") { due = Calendar.current.date(byAdding: .day, value: 7, to: Date()) }
                    }
                }
                Section {
                    TextField("TestFlight link (https://testflight.apple.com/...)", text: $buildLink)
                        .keyboardType(.URL).textInputAutocapitalization(.never)
                } header: { Text("Test build") } footer: { Text("Use a TestFlight public link so the client can install it in one tap.") }
                Section("Pictures") {
                    if !images.isEmpty {
                        ForEach(images, id: \.self) { p in
                            Text(p.components(separatedBy: "/").last ?? p).font(Theme.sans(13))
                        }.onDelete { images.remove(atOffsets: $0) }
                    }
                    PhotosPicker(selection: $picks, maxSelectionCount: 8, matching: .images) {
                        Label(uploading ? "Uploading..." : "Add screenshots or photos", systemImage: "photo.on.rectangle")
                    }
                    .disabled(uploading)
                }
                if checkpoint != nil {
                    Section { Button("Delete checkpoint", role: .destructive) { confirmDelete = true } }
                }
                if let error { Text(error).foregroundStyle(Theme.clay) }
            }
            .font(Theme.sans(15))
            .navigationTitle(checkpoint == nil ? "New checkpoint" : "Edit checkpoint")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { Task { await save() } }.disabled(title.trimmed.isEmpty || uploading) }
            }
            .onAppear(perform: fill)
            .onChange(of: picks) { _, items in Task { await upload(items) } }
            .confirmationDialog("Delete this checkpoint?", isPresented: $confirmDelete) {
                Button("Delete", role: .destructive) { Task { if let c = checkpoint { try? await store.deleteCheckpoint(c) }; dismiss() } }
            }
        }
    }

    private func fill() {
        guard let c = checkpoint else { return }
        kind = c.kind; title = c.title; detail = c.detail ?? ""; buildLink = c.buildLink ?? ""; due = c.due; images = c.images
    }

    private func upload(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        uploading = true; defer { uploading = false; picks = [] }
        for item in items {
            guard let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) else { continue }
            let jpeg = img.resizedForUpload().jpegData(compressionQuality: 0.82) ?? data
            do { images.append(try await API.shared.uploadImage(jpeg, project: store.project.id, folder: "checkpoints")) }
            catch { self.error = error.localizedDescription }
        }
    }

    private func save() async {
        let link = buildLink.trimmed
        if !link.isEmpty && !link.hasPrefix("https://") { error = "The test build link should start with https://"; return }
        let fields: [String: Any] = ["kind": kind, "title": title.trimmed, "detail": detail.trimmed.isEmpty ? NSNull() : detail.trimmed,
                                     "build_link": link.isEmpty ? NSNull() : link, "due_date": due.map(Day.string) ?? NSNull(), "images": images]
        do { try await store.saveCheckpoint(checkpoint, fields: fields); dismiss() } catch { self.error = error.localizedDescription }
    }
}

extension UIImage {
    /// Longest side 2000 px, so uploads stay small.
    func resizedForUpload() -> UIImage {
        let maxSide: CGFloat = 2000
        let s = max(size.width, size.height)
        guard s > maxSide else { return self }
        let scale = maxSide / s
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        return UIGraphicsImageRenderer(size: target).image { _ in draw(in: CGRect(origin: .zero, size: target)) }
    }
}
