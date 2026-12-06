import SwiftUI

// MARK: Requests inbox

struct StudioRequestsView: View {
    @State private var rows: [AppRequest] = []
    @State private var filter = "open"
    @State private var error: String?
    @State private var loaded = false

    private var shown: [AppRequest] {
        switch filter {
        case "open": rows.filter(\.isOpen)
        case "won": rows.filter { $0.status == "won" }
        default: rows.filter { $0.status != "spam" }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(upright: "Requests,", italic: "in order", size: 38).padding(.top, 8)
                    Picker("", selection: $filter) {
                        Text("Open (\(rows.filter(\.isOpen).count))").tag("open")
                        Text("Won").tag("won")
                        Text("All").tag("all")
                    }.pickerStyle(.segmented)
                    if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
                    if loaded && shown.isEmpty {
                        Text("Nothing here yet.").font(Theme.sans(14)).foregroundStyle(Theme.graphite).padding(.top, 12)
                    }
                    ForEach(shown) { r in
                        NavigationLink(value: r) {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(r.title).font(Theme.sans(16, weight: .semibold))
                                    Spacer()
                                    Text(Fmt.ago(r.createdAt)).font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                                }
                                Text(r.details).font(Theme.sans(13)).foregroundStyle(Theme.graphite).lineLimit(2).multilineTextAlignment(.leading)
                                HStack(spacing: 6) {
                                    Pill(text: RequestStatus(rawValue: r.status)?.label ?? r.status, selected: r.status == "new")
                                    if let plan = r.plan, !plan.isEmpty { Pill(text: plan) }
                                    if let f = r.followUp { Pill(text: "Follow up \(f)", symbol: "bell") }
                                }
                            }
                            .foregroundStyle(Theme.ink)
                            .card()
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(20)
            }
            .linenScreen()
            .navigationDestination(for: AppRequest.self) { RequestDetailView(request: $0) { await load() } }
            .navigationDestination(for: Project.self) { ProjectRoomView(project: $0, studio: true) }
            .task { await load() }
            .refreshable { await load() }
        }
    }

    private func load() async {
        do { rows = try await API.shared.select("developist_requests", ["order": "created_at.desc"]); error = nil }
        catch { self.error = error.localizedDescription }
        loaded = true
    }
}

struct RequestDetailView: View {
    @State var request: AppRequest
    var reload: () async -> Void
    @Environment(\.openURL) private var openURL
    @State private var pkgName = ""
    @State private var features = 0
    @State private var addons: Set<String> = []
    @State private var setup = ""
    @State private var monthly = ""
    @State private var notes = ""
    @State private var followUp: Date?
    @State private var message: String?
    @State private var started: Project?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    SectionTitle(upright: "", italic: request.title, size: 36)
                    Text("\(request.name) · \(request.email)").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                }
                info
                LeadChat(request: request, studio: true)
                statusCard
                quoteCard
                if let message { Text(message).font(Theme.sans(13)).foregroundStyle(Theme.graphite) }
                Button("Reply by email") { reply() }.buttonStyle(SecondaryButtonStyle())
                Button("Start project") { Task { await start() } }.buttonStyle(PrimaryButtonStyle())
                    .disabled(Catalog.package(pkgName) == nil)
            }
            .padding(20)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $started) { ProjectRoomView(project: $0, studio: true) }
        .onAppear(perform: fill)
    }

    private var info: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(request.details).font(Theme.sans(15)).textSelection(.enabled)
            Divider().overlay(Theme.hairline)
            ForEach(facts, id: \.0) { f in
                HStack(alignment: .top) {
                    Text(f.0).font(Theme.sans(13)).foregroundStyle(Theme.graphite).frame(width: 90, alignment: .leading)
                    Text(f.1).font(Theme.sans(13)).textSelection(.enabled)
                }
            }
        }
        .card()
    }

    private var facts: [(String, String)] {
        [("Website", request.website ?? ""), ("Type", request.businessType ?? ""), ("Wants", (request.wants ?? []).joined(separator: ", ")),
         ("Plan", request.plan ?? ""), ("Budget", request.budget ?? ""), ("Timeline", request.timeline ?? ""), ("Heard", request.heard ?? ""),
         ("Sent", request.createdAt.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "")].filter { !$0.1.isEmpty }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: "Status")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(RequestStatus.allCases) { s in
                        Button { Task { await patch(["status": s.rawValue]); request.status = s.rawValue } } label: {
                            Pill(text: s.label, selected: request.status == s.rawValue)
                        }.buttonStyle(.plain)
                    }
                }
            }
            HStack {
                Text("Follow up").font(Theme.sans(14))
                Spacer()
                if let f = followUp {
                    DatePicker("", selection: Binding(get: { f }, set: { followUp = $0 }), displayedComponents: .date).labelsHidden()
                    Button { followUp = nil } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.graphite) }
                } else {
                    Button("Add date") { followUp = Calendar.current.date(byAdding: .day, value: 2, to: Date()) }.font(Theme.sans(14, weight: .medium))
                }
            }
            Field(label: "Notes", text: $notes, axis: .vertical)
            Button("Save") {
                Task {
                    var p: [String: Any] = ["notes": notes]
                    if let f = followUp { p["follow_up"] = f.formatted(.iso8601.year().month().day()) } else { p["follow_up"] = NSNull() }
                    await patch(p)
                }
            }.buttonStyle(SecondaryButtonStyle())
        }
        .card()
    }

    private var quoteCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: "Build a quote")
            Picker("Package", selection: $pkgName) {
                Text("Choose").tag("")
                ForEach(Catalog.packages) { Text($0.name).tag($0.name) }
            }
            .onChange(of: pkgName) { _, _ in recalc() }
            Stepper("Extra features: \(features)", value: $features, in: 0...20).font(Theme.sans(14))
                .onChange(of: features) { _, _ in recalc() }
            ForEach(Catalog.addons) { a in
                Toggle(a.label, isOn: Binding(get: { addons.contains(a.id) },
                                              set: { on in if on { addons.insert(a.id) } else { addons.remove(a.id) }; recalc() }))
                .font(Theme.sans(14))
            }
            HStack {
                Field(label: "Setup $", text: $setup, keyboard: .numberPad)
                Field(label: "Monthly $", text: $monthly, keyboard: .numberPad)
            }
            Button("Save quote") {
                Task {
                    await patch(["package": pkgName, "quote_setup": Int(setup) ?? NSNull(), "quote_monthly": Int(monthly) ?? NSNull(),
                                 "addons": Array(addons), "status": request.status == "new" || request.status == "replied" ? "quoted" : request.status])
                }
            }.buttonStyle(SecondaryButtonStyle())
        }
        .card()
    }

    private func fill() {
        pkgName = Catalog.package(request.package) != nil ? request.package! : (Catalog.package(request.plan) != nil ? request.plan! : "")
        setup = request.quoteSetup.map(String.init) ?? ""
        monthly = request.quoteMonthly.map(String.init) ?? ""
        notes = request.notes ?? ""
        followUp = request.followUp.flatMap(API.parseDate)
        if setup.isEmpty { recalc() }
    }

    private func recalc() {
        guard let pkg = Catalog.package(pkgName) else { return }
        let q = Catalog.quote(pkg, addons: addons, features: features)
        setup = String(q.setup); monthly = String(q.monthly)
    }

    private func patch(_ p: [String: Any]) async {
        do { try await API.shared.update("developist_requests", id: request.id, p); message = "Saved."; await reload() }
        catch { message = error.localizedDescription }
    }

    private func reply() {
        let subject = "Your app request with The Developist"
        let body = "Hi \(request.name.split(separator: " ").first.map(String.init) ?? request.name),\n\nThanks for reaching out about \(request.title)."
        var c = URLComponents(); c.scheme = "mailto"; c.path = request.email
        c.queryItems = [URLQueryItem(name: "subject", value: subject), URLQueryItem(name: "body", value: body)]
        if let url = c.url { openURL(url) }
        if request.status == "new" { Task { await patch(["status": "replied"]); request.status = "replied" } }
    }

    /// Same as admin.html startProject: project row, starter checklist, request marked won.
    private func start() async {
        guard let pkg = Catalog.package(pkgName) else { return }
        do {
            let project: Project = try await API.shared.insert("developist_projects", [
                "request_id": request.id.uuidString.lowercased(), "client_name": request.name, "client_email": request.email.lowercased(),
                "business": request.title, "package": pkg.name, "scope": Catalog.scopes[pkg.name] ?? "", "timeline": pkg.timeline,
                "founding": addons.contains("founding"),
                "quote_setup": Int(setup) ?? pkg.setup, "quote_monthly": Int(monthly) ?? pkg.monthly])
            let tasks = Catalog.starterTasks(for: pkg.name).enumerated().map { i, t -> [String: Any] in
                ["project_id": project.id.uuidString.lowercased(), "sort": i, "owner": t.owner, "title": t.title,
                 "detail": t.detail.isEmpty ? NSNull() : t.detail]
            }
            try await API.shared.insertMany("developist_tasks", tasks)
            try await API.shared.update("developist_requests", id: request.id, ["status": "won"])
            request.status = "won"
            await reload()
            started = project
        } catch {
            message = "Could not start: \(error.localizedDescription)"
        }
    }
}

// MARK: Projects board

struct StudioProjectsView: View {
    @State private var projects: [Project] = []
    @State private var tasks: [UUID: [ProjectTask]] = [:]
    @State private var lastUpdates: [UUID: Date] = [:]
    @State private var error: String?
    @State private var showClosed = false

    private func progress(_ p: Project) -> ProjectProgress {
        ProjectProgress(project: p, tasks: tasks[p.id] ?? [], lastUpdate: lastUpdates[p.id])
    }
    private var checkIns: [Project] { projects.filter { progress($0).needsCheckIn } }

    private var groups: [(Stage, [Project])] {
        Stage.allCases.compactMap { s in
            if !showClosed && (s == .closed) { return nil }
            let list = projects.filter { $0.stageInfo == s }
            return list.isEmpty ? nil : (s, list)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SectionTitle(upright: "Every", italic: "project", size: 38).padding(.top, 8)
                    totals
                    if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
                    if !checkIns.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Eyebrow(text: "Check in this week")
                            ForEach(checkIns) { p in
                                NavigationLink(value: p) {
                                    HStack {
                                        Text(p.business).font(Theme.sans(15, weight: .semibold))
                                        Spacer()
                                        Text(lastUpdates[p.id].map { "updated " + Fmt.ago($0) } ?? "no update yet")
                                            .font(Theme.sans(12)).foregroundStyle(Theme.clay)
                                    }.foregroundStyle(Theme.ink)
                                }.buttonStyle(.plain)
                            }
                        }.card()
                    }
                    if projects.isEmpty {
                        Text("No projects yet. Open a request and tap Start project.").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                    }
                    ForEach(groups, id: \.0) { stage, list in
                        VStack(alignment: .leading, spacing: 10) {
                            Eyebrow(text: "\(stage.label) · \(list.count)")
                            ForEach(list) { p in
                                NavigationLink(value: p) { ProjectRow(project: p, progress: progress(p)) }.buttonStyle(.plain)
                            }
                        }
                    }
                    Toggle("Show closed projects", isOn: $showClosed).font(Theme.sans(14))
                }
                .padding(20)
            }
            .linenScreen()
            .navigationDestination(for: Project.self) { ProjectRoomView(project: $0, studio: true) }
            .task { await load() }
            .refreshable { await load() }
        }
    }

    /// Money at a glance: setup booked and paid, and monthly plans running.
    private var totals: some View {
        let active = projects.filter { $0.stageInfo != .closed }
        let booked = active.reduce(0) { $0 + ($1.quoteSetup ?? 0) }
        let paid = projects.reduce(0) { sum, p in sum + (p.depositPaidAt != nil ? p.depositAmount : 0) + (p.finalPaidAt != nil ? p.finalAmount : 0) }
        let mrr = projects.filter { $0.monthlyStartedAt != nil && $0.stageInfo != .closed }.reduce(0) { $0 + ($1.quoteMonthly ?? 0) }
        return HStack(spacing: 10) {
            stat("Booked", Fmt.money(booked))
            stat("Paid", Fmt.money(paid))
            stat("Monthly", Fmt.money(mrr))
        }
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Eyebrow(text: label)
            Text(value).font(Theme.serif(24))
        }
        .card()
    }

    private func load() async {
        do {
            projects = try await API.shared.select("developist_projects", ["order": "updated_at.desc"])
            let allTasks: [ProjectTask] = try await API.shared.select("developist_tasks", ["order": "sort"])
            tasks = Dictionary(grouping: allTasks, by: \.projectId)
            let updates: [ProjectMessage] = try await API.shared.select("developist_messages",
                ["kind": "eq.update", "from_studio": "is.true", "order": "created_at.desc", "limit": "500"])
            var latest: [UUID: Date] = [:]
            for m in updates where latest[m.projectId] == nil { latest[m.projectId] = m.createdAt }
            lastUpdates = latest
            error = nil
        } catch { self.error = error.localizedDescription }
    }
}

// MARK: Editing a project (studio)

struct ProjectEditorView: View {
    let store: ProjectStore
    @Environment(\.dismiss) private var dismiss
    @State private var stage = "proposal"
    @State private var nextStep = ""
    @State private var scope = ""
    @State private var timeline = ""
    @State private var setup = ""
    @State private var monthly = ""
    @State private var depositLink = ""
    @State private var finalLink = ""
    @State private var monthlyLink = ""
    @State private var depositPaid = false
    @State private var finalPaid = false
    @State private var monthlyStarted = false
    @State private var testLink = ""
    @State private var liveLink = ""
    @State private var sendAgreement = false
    @State private var error: String?
    @State private var saving = false

    private var p: Project { store.project }

    var body: some View {
        NavigationStack {
            Form {
                Section("Stage") {
                    Picker("Stage", selection: $stage) { ForEach(Stage.allCases) { Text($0.label).tag($0.rawValue) } }
                    TextField("Next step (the client sees this)", text: $nextStep, axis: .vertical)
                }
                Section("Proposal") {
                    TextField("Timeline", text: $timeline)
                    TextField("Scope", text: $scope, axis: .vertical).lineLimit(4...12)
                    TextField("Setup $", text: $setup).keyboardType(.numberPad)
                    TextField("Monthly $", text: $monthly).keyboardType(.numberPad)
                }
                Section {
                    if p.agreementSignedAt != nil {
                        Label("Signed by \(p.agreementSignedName ?? "") on \(Fmt.day(p.agreementSignedAt))", systemImage: "checkmark.seal")
                    } else {
                        Toggle(p.agreementText == nil ? "Send agreement with these prices" : "Resend agreement with these prices", isOn: $sendAgreement)
                    }
                } header: { Text("Agreement") } footer: {
                    Text("Uses the standard agreement, version \(Catalog.agreementVersion). Have a lawyer review it before real clients sign.")
                }
                Section {
                    TextField("Deposit link", text: $depositLink).keyboardType(.URL).textInputAutocapitalization(.never)
                    Toggle("Deposit paid", isOn: $depositPaid)
                    TextField("Final payment link", text: $finalLink).keyboardType(.URL).textInputAutocapitalization(.never)
                    Toggle("Final paid", isOn: $finalPaid)
                    TextField("Monthly plan link", text: $monthlyLink).keyboardType(.URL).textInputAutocapitalization(.never)
                    Toggle("Monthly plan started", isOn: $monthlyStarted)
                } header: { Text("Payments") } footer: { Text("Paste Stripe payment links once Stripe is set up. Pay buttons stay hidden until a link is here.") }
                Section("Links") {
                    TextField("Test link (TestFlight or preview)", text: $testLink).keyboardType(.URL).textInputAutocapitalization(.never)
                    TextField("Live link (App Store or site)", text: $liveLink).keyboardType(.URL).textInputAutocapitalization(.never)
                }
                if let error { Text(error).foregroundStyle(Theme.clay) }
            }
            .font(Theme.sans(15))
            .navigationTitle(p.business)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(saving ? "Saving" : "Save") { Task { await save() } }.disabled(saving) }
            }
            .onAppear(perform: fill)
        }
    }

    private func fill() {
        stage = p.stage; nextStep = p.nextStep ?? ""; scope = p.scope ?? ""; timeline = p.timeline ?? ""
        setup = p.quoteSetup.map(String.init) ?? ""; monthly = p.quoteMonthly.map(String.init) ?? ""
        depositLink = p.depositLink ?? ""; finalLink = p.finalLink ?? ""; monthlyLink = p.monthlyLink ?? ""
        depositPaid = p.depositPaidAt != nil; finalPaid = p.finalPaidAt != nil; monthlyStarted = p.monthlyStartedAt != nil
        testLink = p.testLink ?? ""; liveLink = p.liveLink ?? ""
    }

    private func save() async {
        saving = true; defer { saving = false }
        func opt(_ s: String) -> Any { s.trimmed.isEmpty ? NSNull() : s.trimmed }
        func stamp(_ on: Bool, _ existing: Date?) -> Any { on ? API.iso(existing ?? Date()) : NSNull() }
        var patch: [String: Any] = [
            "stage": stage, "next_step": opt(nextStep), "scope": opt(scope), "timeline": opt(timeline),
            "quote_setup": Int(setup) ?? NSNull(), "quote_monthly": Int(monthly) ?? NSNull(),
            "deposit_link": opt(depositLink), "final_link": opt(finalLink), "monthly_link": opt(monthlyLink),
            "deposit_paid_at": stamp(depositPaid, p.depositPaidAt), "final_paid_at": stamp(finalPaid, p.finalPaidAt),
            "monthly_started_at": stamp(monthlyStarted, p.monthlyStartedAt),
            "test_link": opt(testLink), "live_link": opt(liveLink),
        ]
        if sendAgreement && p.agreementSignedAt == nil {
            var draft = p
            draft.quoteSetup = Int(setup); draft.quoteMonthly = Int(monthly)
            patch["agreement_text"] = Catalog.agreementText(draft)
            patch["agreement_version"] = Catalog.agreementVersion
            if ["proposal"].contains(stage) { patch["stage"] = "agreement" }
        }
        do { try await store.save(patch); dismiss() } catch { self.error = error.localizedDescription }
    }
}
