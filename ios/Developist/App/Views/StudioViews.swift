import SwiftUI

// MARK: Requests inbox

struct StudioRequestsView: View {
    @State private var rows: [AppRequest] = []
    @State private var filter = "open"
    @State private var error: String?
    @State private var loaded = false
    @State private var demoOpen: AppRequest?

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
                                    if let f = r.followUp.flatMap(Day.parse) { Pill(text: "Follow up \(Day.label(f))", symbol: "bell") }
                                    if r.talk == "messages" { Pill(text: "Messages", symbol: "text.bubble") }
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
            .navigationDestination(item: $demoOpen) { RequestDetailView(request: $0) { await load() } }
            .navigationDestination(for: Project.self) { ProjectRoomView(project: $0, studio: true) }
            .task { await load() }
            .refreshable { await load() }
        }
    }

    private func load() async {
        do { rows = try await API.shared.select("developist_requests", ["order": "created_at.desc"]); error = nil }
        catch { self.error = error.localizedDescription }
        if !loaded, ["request", "quote", "compare"].contains(Demo.screen ?? ""), let r = rows.first(where: { $0.status == "new" }) { demoOpen = r }
        loaded = true
    }
}

struct RequestDetailView: View {
    @State var request: AppRequest
    var reload: () async -> Void
    @Environment(\.openURL) private var openURL
    @State private var pkgName = ""
    @State private var small = 0
    @State private var medium = 0
    @State private var large = 0
    @State private var addons: Set<String> = []
    @State private var waived: Set<String> = []
    @State private var showMore = false
    @State private var setup = ""
    @State private var monthly = ""
    @State private var notes = ""
    @State private var savedNotes = ""
    @State private var followUp: Date?
    @State private var picking = false
    @State private var pickDay = Calendar.current.date(byAdding: .day, value: 2, to: Date()) ?? Date()
    @State private var message: String?
    @State private var sending = false
    @State private var started: Project?

    private var stage: RequestStatus { RequestStatus(rawValue: request.status) ?? .new }
    private var talk: TalkPref? { request.talk.flatMap(TalkPref.init) }

    var body: some View {
        ScrollViewReader { reader in
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                info
                stageCard
                LeadChat(request: request, studio: true) {
                    if request.status == "new" { await setStage(.replied, quiet: true) }
                }
                followUpCard
                quoteCard.id("quote")
                notesCard
                if let message {
                    Label(message, systemImage: "checkmark.circle").font(Theme.sans(13)).foregroundStyle(Theme.moss)
                }
                VStack(spacing: 10) {
                    Button { Task { await start() } } label: { Label("Start project", systemImage: "arrow.right.circle") }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(Catalog.package(pkgName) == nil || request.status == "won")
                        .opacity(Catalog.package(pkgName) == nil || request.status == "won" ? 0.4 : 1)
                    Text(request.status == "won" ? "Already started. Find it under Projects."
                         : "When they say yes: makes their project room with the proposal, starter checklist, and your prices, and marks this Won.")
                        .font(Theme.sans(12)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
                    Button("Reply by email instead") { reply() }
                        .font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.ink).padding(.top, 4)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $started) { ProjectRoomView(project: $0, studio: true) }
        .onAppear {
            fill()
            if Demo.screen == "quote" || Demo.screen == "compare" {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { reader.scrollTo(Demo.screen == "compare" ? "checks" : "quote", anchor: .top) }
            }
        }
        }
    }

    // MARK: Header and facts

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(upright: "", italic: request.title, size: 36)
            Text("\(request.name) · \(request.email)").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
            HStack(spacing: 6) {
                Pill(text: stage.label, selected: stage == .new)
                if let badge = talk?.badge {
                    HStack(spacing: 0) { Pill(text: badge, symbol: talk == .messages ? "text.bubble" : "phone"); InfoButton(topic: .talk) }
                }
            }
        }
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
         ("Plan", request.plan ?? ""), ("Budget", request.budget ?? ""), ("Timeline", request.timeline ?? ""),
         ("Talk", talk?.label ?? ""), ("Heard", request.heard ?? ""),
         ("Sent", request.createdAt.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "")].filter { !$0.1.isEmpty }
    }

    // MARK: Stage

    private var stageCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 2) {
                Eyebrow(text: "Where it stands")
                Spacer()
                InfoButton(topic: .requestStages)
            }
            FlowLayout(spacing: 6) {
                ForEach(RequestStatus.allCases) { s in
                    Button { Task { await setStage(s) } } label: { Pill(text: s.label, selected: stage == s) }
                        .buttonStyle(.plain)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(stage.meaning).font(Theme.sans(15, weight: .medium)).fixedSize(horizontal: false, vertical: true)
                stageLine("Client sees", stage.clientSees)
                stageLine("Shows in", stage.listEffect)
                stageLine("Next", stage.nextStep)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.linen, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Text("Tapping a stage only changes the label. It never messages the client.")
                .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
        }
        .card()
    }

    private func stageLine(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label).font(Theme.sans(12, weight: .semibold)).foregroundStyle(Theme.graphite).frame(width: 74, alignment: .leading)
            Text(value).font(Theme.sans(13)).fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Follow-up

    private var followUpCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: "Remind me to follow up")
            if let f = followUp {
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: "bell.fill").font(.system(size: 15)).foregroundStyle(Theme.ink)
                        .frame(width: 34, height: 34).background(Theme.linen, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(f.formatted(.dateTime.weekday(.wide).month(.wide).day())).font(Theme.sans(15, weight: .semibold))
                        Text("9 AM notification, and it shows on Today").font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                    }
                    Spacer()
                    Menu {
                        ForEach(quickDays, id: \.0) { q in Button(q.0) { Task { await setFollowUp(q.1) } } }
                        Button("Pick a date") { pickDay = f; picking = true }
                        Divider()
                        Button("Clear reminder", role: .destructive) { Task { await setFollowUp(nil) } }
                    } label: {
                        Text("Change").font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.ink)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
                    }
                }
            } else {
                Text("If you haven't heard back by then, you'll get a nudge.").font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                FlowLayout(spacing: 6) {
                    ForEach(quickDays, id: \.0) { q in
                        Button { Task { await setFollowUp(q.1) } } label: { Pill(text: q.0) }.buttonStyle(.plain)
                    }
                    Button { picking = true } label: { Pill(text: "Pick a date", symbol: "calendar") }.buttonStyle(.plain)
                }
            }
            if picking {
                DatePicker("Day", selection: $pickDay, in: Date()..., displayedComponents: .date)
                    .datePickerStyle(.graphical).tint(Theme.ink)
                HStack {
                    Button("Cancel") { picking = false }.buttonStyle(SecondaryButtonStyle())
                    Button("Set reminder") { Task { await setFollowUp(pickDay); picking = false } }.buttonStyle(PrimaryButtonStyle())
                }
            }
        }
        .card()
    }

    private var quickDays: [(String, Date)] {
        let cal = Calendar.current, today = cal.startOfDay(for: Date())
        return [("Tomorrow", 1), ("In 3 days", 3), ("Next week", 7)].map { ($0.0, cal.date(byAdding: .day, value: $0.1, to: today) ?? today) }
    }

    private func setFollowUp(_ day: Date?) async {
        followUp = day
        let value: Any = day.map { Day.string($0) as Any } ?? NSNull()
        await patch(["follow_up": value], note: day.map { "Reminder set for \($0.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))." } ?? "Reminder cleared.")
        request.followUp = day.map(Day.string)
        Reminders.followUp(request, on: day)
    }

    // MARK: Notes

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Eyebrow(text: "Private notes")
                Spacer()
                Label("Only you see these", systemImage: "lock").font(Theme.sans(11)).foregroundStyle(Theme.graphite)
            }
            TextField("What they care about, who decides, what you promised", text: $notes, axis: .vertical)
                .font(Theme.sans(15)).lineLimit(3...10)
                .padding(12)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
            if notes != savedNotes {
                Button("Save notes") { Task { await patch(["notes": notes], note: "Notes saved."); savedNotes = notes } }
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
        .card()
    }

    // MARK: Quote

    private var pkg: Catalog.Package? { Catalog.package(pkgName) }
    private var draft: QuoteHelper.Draft { QuoteHelper.draft(for: request, package: pkgName.isEmpty ? nil : pkgName) }
    private var charged: [QuoteHelper.Line] { draft.extras.filter { !waived.contains($0.name) } }
    private var extrasTotal: Int { charged.reduce(0) { $0 + ($1.size?.price ?? 0) } + small * 500 + medium * 1000 + large * 2000 }

    private var quoteCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 2) {
                Eyebrow(text: "Build a quote")
                Spacer()
                InfoButton(topic: .quoteGuide)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("1. Package").font(Theme.sans(13, weight: .semibold))
                HStack(spacing: 6) {
                    ForEach(Catalog.packages) { p in
                        Button { pkgName = p.name; waived = []; recalc() } label: { Pill(text: p.name, selected: pkgName == p.name) }.buttonStyle(.plain)
                    }
                }
                if let pkg {
                    if request.package == nil && request.quoteSetup == nil { hint("Suggested: \(draft.packageWhy)") }
                    hint(packageHint(pkg))
                } else {
                    hint(request.plan.flatMap(Catalog.package) != nil ? "They picked \(request.plan!). Start there unless what they wrote needs more."
                                                                     : "They weren't sure. Shopify store: Shop App. Bookings or forms: Web App. Accounts or anything unusual: Custom App.")
                }
            }
            if pkg != nil {
                VStack(alignment: .leading, spacing: 10) {
                    Text("2. What they asked for").font(Theme.sans(13, weight: .semibold))
                    hint("Filled in from their request. Tap Free on anything you'd rather include.")
                    ForEach(draft.lines) { line in askedRow(line) }
                    ForEach(draft.notes, id: \.self) { n in checkLine("lightbulb", n, tone: .plain) }
                    DisclosureGroup(isExpanded: $showMore) {
                        VStack(alignment: .leading, spacing: 8) {
                            counter("Small", "$500", "A screen with no new data: FAQ, size guide, About", $small)
                            counter("Medium", "$1,000", "Saves data or uses their store: wishlist, reviews, quiz", $medium)
                            counter("Large", "$2,000+", "Accounts, payments, another service: booking, loyalty", $large)
                        }.padding(.top, 8)
                    } label: {
                        Text("Add something not listed").font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.ink)
                    }
                    .tint(Theme.ink)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: "heart").font(.system(size: 12, weight: .semibold))
                        Text("Small changes are never extras. Text, photos, colors, and little layout fixes are covered by their monthly tweak time, so you never bill for those.")
                            .font(Theme.sans(12)).fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(Theme.moss)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("3. Options").font(Theme.sans(13, weight: .semibold))
                    ForEach(Catalog.addons) { a in
                        Toggle(isOn: Binding(get: { addons.contains(a.id) },
                                             set: { on in if on { addons.insert(a.id) } else { addons.remove(a.id) }; recalc() })) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(a.label).font(Theme.sans(14))
                                Text(a.note).font(Theme.sans(11)).foregroundStyle(Theme.graphite)
                            }
                        }
                        .tint(Theme.ink)
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("4. Price").font(Theme.sans(13, weight: .semibold))
                    HStack {
                        Field(label: "Setup $", text: $setup, keyboard: .numberPad)
                        Field(label: "Monthly $", text: $monthly, keyboard: .numberPad)
                    }
                    hint("Filled in from the numbers above. Type over them if you want a round number.")
                }
                checks.id("checks")
                if let total = Int(setup) { MarketCompare(package: pkgName, setup: total, monthly: Int(monthly) ?? 0, studio: true).id("compare") }
                Button(sending ? "Sending..." : request.status == "quoted" ? "Send updated quote" : "Send quote to client") { Task { await sendQuote() } }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(Int(setup) == nil || sending)
                Text("They see the price on their request and get a notification. Nothing is charged until they sign the agreement.")
                    .font(Theme.sans(12)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
                Button("Save without sending") { Task { await saveQuote(send: false) } }
                    .font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.ink).frame(maxWidth: .infinity)
            }
        }
        .card()
    }

    private func hint(_ text: String) -> some View {
        Text(text).font(Theme.sans(13)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
    }

    private func counter(_ name: String, _ price: String, _ example: String, _ value: Binding<Int>) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text("\(name) · \(price)").font(Theme.sans(14, weight: .medium))
                Text(example).font(Theme.sans(11)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            HStack(spacing: 0) {
                Button { if value.wrappedValue > 0 { value.wrappedValue -= 1; recalc() } } label: {
                    Image(systemName: "minus").frame(width: 32, height: 32)
                }
                Text("\(value.wrappedValue)").font(Theme.sans(15, weight: .semibold)).monospacedDigit().frame(minWidth: 22)
                Button { if value.wrappedValue < 10 { value.wrappedValue += 1; recalc() } } label: {
                    Image(systemName: "plus").frame(width: 32, height: 32)
                }
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.ink)
            .buttonStyle(.plain)
            .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
        }
    }

    private func askedRow(_ line: QuoteHelper.Line) -> some View {
        let free = waived.contains(line.name)
        return HStack(alignment: .center, spacing: 10) {
            Image(systemName: line.size == nil || free ? "checkmark.circle.fill" : "plus.circle.fill")
                .font(.system(size: 16)).foregroundStyle(line.size == nil || free ? Theme.moss : Theme.ink)
            VStack(alignment: .leading, spacing: 1) {
                Text(line.name).font(Theme.sans(14, weight: .medium))
                Text(line.size == nil ? "Included. \(line.why)" : free ? "You're including it free" : "\(line.size!.label) extra. \(line.why)")
                    .font(Theme.sans(11)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            if let size = line.size {
                Button {
                    if free { waived.remove(line.name) } else { waived.insert(line.name) }
                    recalc()
                } label: {
                    Text(free ? "Free" : Fmt.money(size.price)).font(Theme.sans(13, weight: .semibold))
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(free ? Theme.linen : Theme.card, in: Capsule())
                        .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
                        .foregroundStyle(free ? Theme.moss : Theme.ink)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(free ? "Charge for \(line.name)" : "Include \(line.name) free")
            }
        }
    }

    private func packageHint(_ p: Catalog.Package) -> String {
        switch p.name {
        case "Web App": "\(Fmt.money(p.setup)) + \(Fmt.money(p.monthly))/mo, \(p.timeline). Up to 5 screens, forms, bookings, a loyalty card. No App Store, so no Apple account needed."
        case "Shop App": "\(Fmt.money(p.setup)) + \(Fmt.money(p.monthly))/mo, \(p.timeline). Their Shopify store as an iPhone app with push, wishlist, rewards. They need their own Apple developer account ($99 a year)."
        default: "From \(Fmt.money(p.setup)) + \(Fmt.money(p.monthly))/mo, \(p.timeline). Accounts, its own database, unusual flows. Add a Large extra for each big piece beyond the basics."
        }
    }

    /// Quick checks before sending: the math, the budget they gave, the timeline, and the hours it pays for.
    @ViewBuilder private var checks: some View {
        if let pkg, let total = Int(setup) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Check before sending").font(Theme.sans(13, weight: .semibold))
                checkLine("plus.forwardslash.minus", breakdown(pkg), tone: .plain)
                if let b = budgetCheck(total) { checkLine(b.ok ? "checkmark.circle" : "exclamationmark.triangle", b.text, tone: b.ok ? .good : .warn) }
                checkLine("clock", timelineCheck(pkg), tone: .plain)
                checkLine("hourglass", "Pays for about \(total / max(Catalog.hourly, 1)) hours at $\(Catalog.hourly). If it'll take longer, raise the price or trim the scope.", tone: .plain)
                checkLine("arrow.triangle.2.circlepath", "\(Fmt.money(Int(monthly) ?? pkg.monthly)) a month starts at launch: hosting, updates, \(Explain.tweakMinutes(pkg.name) >= 60 ? "\(Explain.tweakMinutes(pkg.name) / 60) hr" : "30 min") of tweaks.", tone: .plain)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.linen, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private enum Tone { case plain, good, warn }

    private func checkLine(_ symbol: String, _ text: String, tone: Tone) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol).font(.system(size: 12, weight: .semibold)).frame(width: 16)
            Text(text).font(Theme.sans(13)).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(tone == .warn ? Theme.clay : tone == .good ? Theme.moss : Theme.ink)
    }

    private func breakdown(_ pkg: Catalog.Package) -> String {
        var parts = ["\(pkg.name) \(Fmt.money(pkg.setup))"]
        if extrasTotal > 0 { parts.append("extras \(Fmt.money(extrasTotal))") }
        let base = pkg.setup + extrasTotal
        if addons.contains("rush") { parts.append("rush +\(Fmt.money(base / 4))") }
        if addons.contains("founding") { parts.append("founding −\(Fmt.money(base / 5))") }
        return parts.joined(separator: ", ") + " (rounded to $50)"
    }

    /// Reads budgets like "$3,500 to $7,500", "Under $1,500", "$15,000 or more".
    private func budgetCheck(_ total: Int) -> (ok: Bool, text: String)? {
        guard let b = request.budget, !b.isEmpty, !b.lowercased().contains("not sure") else { return nil }
        let nums = b.replacingOccurrences(of: ",", with: "").split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        guard let first = nums.first else { return nil }
        let low = b.lowercased().hasPrefix("under") ? 0 : first
        let high = b.lowercased().hasPrefix("under") ? first : (nums.count > 1 ? nums[1] : Int.max)
        if total > high {
            return (false, "Above their budget (\(b)). Offer a smaller first version and list the rest as later extras.")
        }
        if total < low {
            return (true, "Under their budget (\(b)). Room to include more, or keep it simple and fast.")
        }
        return (true, "Inside their budget (\(b)).")
    }

    private func timelineCheck(_ pkg: Catalog.Package) -> String {
        let wantsSoon = (request.timeline ?? "").lowercased().contains("soon")
        if addons.contains("rush") { return "Rush: start within 3 business days, about a third sooner than \(pkg.timeline)." }
        if wantsSoon { return "They want it as soon as possible. Usual timeline is \(pkg.timeline); offer Rush if that's too slow." }
        return "Usually \(pkg.timeline) once they sign and pay the deposit."
    }

    // MARK: Actions

    private func fill() {
        pkgName = Catalog.package(request.package) != nil ? request.package! : (Catalog.package(request.plan) != nil ? request.plan! : "")
        setup = request.quoteSetup.map(String.init) ?? ""
        monthly = request.quoteMonthly.map(String.init) ?? ""
        notes = request.notes ?? ""; savedNotes = notes
        followUp = request.followUp.flatMap(Day.parse)
        if setup.isEmpty {
            let d = QuoteHelper.draft(for: request)
            if pkgName.isEmpty { pkgName = d.package.name }
            if d.rush { addons.insert("rush") }
            if d.connector && pkgName != "Custom App" { addons.insert("connector") }
            recalc()
        }
    }

    private func recalc() {
        guard let pkg else { return }
        let q = Catalog.quote(pkg, addons: addons, features: 0)
        let extra = Double(extrasTotal)
        var add = extra
        if addons.contains("rush") { add += extra * 0.25 }
        if addons.contains("founding") { add -= extra * 0.20 }
        setup = String(q.setup + Int((add / 50).rounded()) * 50); monthly = String(q.monthly)
    }

    private func setStage(_ s: RequestStatus, quiet: Bool = false) async {
        request.status = s.rawValue
        await patch(["status": s.rawValue], note: quiet ? nil : "Moved to \(s.label).")
    }

    private func saveQuote(send: Bool) async {
        guard let pkg else { return }
        var p: [String: Any] = ["package": pkg.name, "quote_setup": Int(setup) ?? NSNull(), "quote_monthly": Int(monthly) ?? NSNull(),
                                "addons": Array(addons)]
        if send && ["new", "replied", "call"].contains(request.status) { p["status"] = "quoted"; request.status = "quoted" }
        request.package = pkg.name; request.quoteSetup = Int(setup); request.quoteMonthly = Int(monthly)
        await patch(p, note: send ? "Quote sent. They'll see it on their request." : "Quote saved. They can't see it yet.")
    }

    private func sendQuote() async {
        sending = true; defer { sending = false }
        await saveQuote(send: true)
        _ = try? await API.shared.function("developist-request", [
            "action": "tell", "request_id": request.id.uuidString.lowercased(), "event": "quote",
            "detail": "\(pkgName): \(Fmt.money(Int(setup))) setup, \(Fmt.money(Int(monthly))) a month after launch"], auth: true)
    }

    private func patch(_ p: [String: Any], note: String? = "Saved.") async {
        do { try await API.shared.update("developist_requests", id: request.id, p); message = note; await reload() }
        catch { message = error.localizedDescription }
    }

    private func reply() {
        let subject = "Your app request with The Developist"
        let body = "Hi \(request.name.split(separator: " ").first.map(String.init) ?? request.name),\n\nThanks for reaching out about \(request.title)."
        var c = URLComponents(); c.scheme = "mailto"; c.path = request.email
        c.queryItems = [URLQueryItem(name: "subject", value: subject), URLQueryItem(name: "body", value: body)]
        if let url = c.url { openURL(url) }
        if request.status == "new" { Task { await setStage(.replied, quiet: true) } }
    }

    /// Same as admin.html startProject: project row, starter checklist, request marked won.
    private func start() async {
        guard let pkg else { return }
        do {
            var row: [String: Any] = [
                "request_id": request.id.uuidString.lowercased(), "client_name": request.name, "client_email": request.email.lowercased(),
                "business": request.title, "package": pkg.name, "scope": Catalog.scopes[pkg.name] ?? "", "timeline": pkg.timeline,
                "founding": addons.contains("founding"),
                "quote_setup": Int(setup) ?? pkg.setup, "quote_monthly": Int(monthly) ?? pkg.monthly]
            if let t = request.talk { row["talk"] = t }
            let project: Project = try await API.shared.insert("developist_projects", row)
            let tasks = Catalog.starterTasks(for: pkg.name).enumerated().map { i, t -> [String: Any] in
                ["project_id": project.id.uuidString.lowercased(), "sort": i, "owner": t.owner, "title": t.title,
                 "detail": t.detail.isEmpty ? NSNull() : t.detail]
            }
            try await API.shared.insertMany("developist_tasks", tasks)
            try await API.shared.update("developist_requests", id: request.id, ["status": "won"])
            request.status = "won"
            Reminders.followUp(request, on: nil)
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
