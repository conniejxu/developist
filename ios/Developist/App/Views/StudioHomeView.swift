import SwiftUI
import Charts

/// Everything across the studio, loaded once for the Today and Money tabs.
@Observable
@MainActor
final class StudioData {
    var projects: [Project] = []
    var tasks: [UUID: [ProjectTask]] = [:]
    var lastUpdates: [UUID: Date] = [:]
    var lastClientMessage: [UUID: ProjectMessage] = [:]
    var lastStudioMessage: [UUID: Date] = [:]
    var checkpoints: [Checkpoint] = []
    var changes: [ChangeRequest] = []
    var charges: [Charge] = []
    var meetings: [Meeting] = []
    var requests: [AppRequest] = []
    var leadMessages: [LeadMessage] = []
    var error: String?
    var loaded = false

    func load() async {
        do {
            async let p: [Project] = API.shared.select("developist_projects", ["order": "updated_at.desc"])
            async let t: [ProjectTask] = API.shared.select("developist_tasks", ["order": "sort"])
            async let m: [ProjectMessage] = API.shared.select("developist_messages", ["order": "created_at.desc", "limit": "1000"])
            async let c: [Checkpoint] = API.shared.select("developist_checkpoints", ["order": "sort"])
            async let ch: [ChangeRequest] = API.shared.select("developist_changes", ["order": "created_at.desc"])
            async let cg: [Charge] = API.shared.select("developist_charges", ["order": "created_at"])
            async let mt: [Meeting] = API.shared.select("developist_meetings", ["order": "starts_at"])
            async let r: [AppRequest] = API.shared.select("developist_requests", ["order": "created_at.desc"])
            async let lm: [LeadMessage] = API.shared.select("developist_lead_messages", ["order": "created_at.desc", "limit": "500"])
            projects = try await p
            tasks = Dictionary(grouping: try await t, by: \.projectId)
            let msgs = try await m
            var updates: [UUID: Date] = [:], client: [UUID: ProjectMessage] = [:], studio: [UUID: Date] = [:]
            for x in msgs {
                if x.fromStudio {
                    if studio[x.projectId] == nil { studio[x.projectId] = x.createdAt }
                    if x.isUpdate && updates[x.projectId] == nil { updates[x.projectId] = x.createdAt }
                } else if client[x.projectId] == nil { client[x.projectId] = x }
            }
            lastUpdates = updates; lastClientMessage = client; lastStudioMessage = studio
            checkpoints = (try? await c) ?? []
            changes = (try? await ch) ?? []
            charges = (try? await cg) ?? []
            meetings = (try? await mt) ?? []
            requests = (try? await r) ?? []
            leadMessages = (try? await lm) ?? []
            error = nil
            Reminders.scheduleStudio(meetings: meetings)
        } catch { self.error = error.localizedDescription }
        loaded = true
    }

    func project(_ id: UUID?) -> Project? { projects.first { $0.id == id } }
    func progress(_ p: Project) -> ProjectProgress { ProjectProgress(project: p, tasks: tasks[p.id] ?? [], lastUpdate: lastUpdates[p.id]) }

    // MARK: What needs the studio

    struct Item: Identifiable, Hashable {
        var id: String { title + detail }
        let symbol: String
        let title: String
        let detail: String
        let urgent: Bool
        let project: Project?
        let request: AppRequest?

        /// A word for what kind of thing it is, shown above the title.
        var kind: String {
            switch symbol {
            case "tray.and.arrow.down": "New request"
            case "bubble.left": "Message"
            case "arrow.uturn.backward.circle": "Changes asked"
            case "checkmark.circle": "Approved"
            case "plus.square.on.square": "To price"
            case "exclamationmark.circle": "Late payment"
            case "calendar.badge.minus": "Cancelling"
            case "clock.badge.exclamationmark": "Quiet project"
            default: "Follow-up"
            }
        }
    }

    var needs: [Item] {
        var out: [Item] = []
        for r in requests where r.status == "new" {
            out.append(Item(symbol: "tray.and.arrow.down", title: "New request: \(r.title)", detail: r.plan ?? r.details, urgent: true, project: nil, request: r))
        }
        for r in requests where r.isOpen {
            if let last = leadMessages.first(where: { $0.requestId == r.id }), !last.fromStudio {
                out.append(Item(symbol: "bubble.left", title: "\(r.title) wrote", detail: last.body, urgent: true, project: nil, request: r))
            }
        }
        for p in projects where p.stageInfo != .closed {
            if let msg = lastClientMessage[p.id], (lastStudioMessage[p.id] ?? .distantPast) < (msg.createdAt ?? .distantPast) {
                out.append(Item(symbol: "bubble.left", title: "\(p.business) wrote", detail: msg.body, urgent: true, project: p, request: nil))
            }
        }
        for cp in checkpoints where cp.state == .changes {
            out.append(Item(symbol: "arrow.uturn.backward.circle", title: "\(project(cp.projectId)?.business ?? "Client") wants changes", detail: "\(cp.title): \(cp.clientNote ?? "")", urgent: true, project: project(cp.projectId), request: nil))
        }
        for cp in checkpoints where cp.state == .approved {
            guard let at = cp.decidedAt, Date().timeIntervalSince(at) < 3 * 86_400 else { continue }
            out.append(Item(symbol: "checkmark.circle", title: "\(project(cp.projectId)?.business ?? "Client") approved \(cp.title)", detail: Fmt.ago(at), urgent: false, project: project(cp.projectId), request: nil))
        }
        for ch in changes where ch.status == "requested" {
            out.append(Item(symbol: "plus.square.on.square", title: "Price a request", detail: "\(project(ch.projectId)?.business ?? ""): \(ch.title)", urgent: false, project: project(ch.projectId), request: nil))
        }
        for c in charges where c.isLate {
            out.append(Item(symbol: "exclamationmark.circle", title: "\(project(c.projectId)?.business ?? "Client") is late", detail: "\(c.label), \(Fmt.money(c.amount))", urgent: true, project: project(c.projectId), request: nil))
        }
        for p in projects where p.plan == .cancelRequested {
            out.append(Item(symbol: "calendar.badge.minus", title: "\(p.business) is cancelling", detail: "Plan ends \(p.planEnds.map(Fmt.day) ?? "soon"). Start the handoff.", urgent: false, project: p, request: nil))
        }
        for p in projects where progress(p).needsCheckIn {
            out.append(Item(symbol: "clock.badge.exclamationmark", title: "Check in with \(p.business)", detail: lastUpdates[p.id].map { "Last update \(Fmt.ago($0))" } ?? "No update yet", urgent: false, project: p, request: nil))
        }
        for r in requests where r.isOpen {
            guard let f = r.followUp.flatMap(Day.parse), Day.until(f) <= 0 else { continue }
            out.append(Item(symbol: "bell", title: "Follow up with \(r.title)", detail: Day.label(f), urgent: false, project: nil, request: r))
        }
        return out
    }

    struct Deadline: Identifiable, Hashable {
        var id: String { "\(title)\(date)" }
        let date: Date
        let title: String
        let detail: String
        let project: Project?
    }

    /// Checkpoint targets and launch dates in the next two weeks, plus anything overdue.
    var deadlines: [Deadline] {
        var out: [Deadline] = []
        for cp in checkpoints where cp.state != .approved && cp.state != .done {
            if let d = cp.due, Day.until(d) <= 14 {
                out.append(Deadline(date: d, title: cp.title, detail: project(cp.projectId)?.business ?? "", project: project(cp.projectId)))
            }
        }
        for p in projects where p.stageInfo != .launched && p.stageInfo != .closed {
            if let d = p.due, Day.until(d) <= 14 { out.append(Deadline(date: d, title: "Launch", detail: p.business, project: p)) }
        }
        return out.sorted { $0.date < $1.date }
    }

    var upcomingCalls: [Meeting] { meetings.filter { $0.isUpcoming && $0.startsAt.timeIntervalSinceNow < 7 * 86_400 } }

    // MARK: Money

    /// Money that came in, by month.
    var paidByMonth: [(Date, Int)] {
        let cal = Calendar.current
        var sums: [Date: Int] = [:]
        func add(_ d: Date?, _ v: Int) { guard let d, v > 0 else { return }; let m = cal.date(from: cal.dateComponents([.year, .month], from: d))!; sums[m, default: 0] += v }
        for p in projects {
            add(p.depositPaidAt, p.depositAmount); add(p.finalPaidAt, p.finalAmount)
            if let start = p.monthlyStartedAt, let monthly = p.quoteMonthly {
                let end = min(Date(), p.plan == .canceled ? (p.planEnds ?? Date()) : Date())
                var m = start
                while m <= end { add(m, monthly); m = cal.date(byAdding: .month, value: 1, to: m) ?? end.addingTimeInterval(1) }
            }
        }
        for c in charges { add(c.paidAt, c.amount) }
        let thisMonth = cal.date(from: cal.dateComponents([.year, .month], from: Date()))!
        // Last six months, starting at the first month money came in (at least three bars).
        let months = (0..<6).reversed().map { i in cal.date(byAdding: .month, value: -i, to: thisMonth)! }
        let firstPaid = months.firstIndex { (sums[$0] ?? 0) > 0 } ?? 3
        return months[min(firstPaid, 3)...].map { ($0, sums[$0] ?? 0) }
    }

    var collected: Int {
        projects.reduce(0) { $0 + ($1.depositPaidAt != nil ? $1.depositAmount : 0) + ($1.finalPaidAt != nil ? $1.finalAmount : 0) }
            + charges.filter { $0.paidAt != nil }.reduce(0) { $0 + $1.amount }
    }
    var booked: Int {
        projects.filter { $0.agreementSignedAt != nil && $0.stageInfo != .closed }.reduce(0) { $0 + ($1.quoteSetup ?? 0) }
            + charges.reduce(0) { $0 + $1.amount }
    }
    var outstanding: Int {
        projects.filter { $0.agreementSignedAt != nil && $0.stageInfo != .closed }
            .reduce(0) { $0 + ($1.depositPaidAt == nil ? $1.depositAmount : 0) + ($1.finalPaidAt == nil ? $1.finalAmount : 0) }
            + charges.filter { $0.paidAt == nil }.reduce(0) { $0 + $1.amount }
    }
    var mrr: Int { projects.filter { $0.plan == .active || $0.plan == .cancelRequested || ($0.monthlyStartedAt != nil && $0.plan == .none) }.reduce(0) { $0 + ($1.quoteMonthly ?? 0) } }
    var growth: Double? {
        let m = paidByMonth
        guard m.count >= 2, m[m.count - 2].1 > 0 else { return nil }
        return Double(m[m.count - 1].1 - m[m.count - 2].1) / Double(m[m.count - 2].1)
    }
    var averageProject: Int {
        let signed = projects.filter { $0.agreementSignedAt != nil }
        return signed.isEmpty ? 0 : signed.reduce(0) { $0 + ($1.quoteSetup ?? 0) } / signed.count
    }
    var winRate: Double? {
        let decided = requests.filter { $0.status == "won" || $0.status == "lost" }
        return decided.isEmpty ? nil : Double(decided.filter { $0.status == "won" }.count) / Double(decided.count)
    }
    var onTime: Double? {
        let finished = checkpoints.filter { ($0.state == .approved || $0.state == .done) && $0.due != nil && $0.sentAt != nil }
        guard !finished.isEmpty else { return nil }
        let ok = finished.filter { cp in Calendar.current.startOfDay(for: cp.sentAt!) <= cp.due! }
        return Double(ok.count) / Double(finished.count)
    }
}

// MARK: Today

struct StudioHomeView: View {
    @State private var data = StudioData()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Eyebrow(text: Date().formatted(.dateTime.weekday(.wide).month(.wide).day()))
                        SectionTitle(upright: "Today at the", italic: "studio", size: 38)
                    }.padding(.top, 8)
                    moneyStrip
                    if let e = data.error { Text(e).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
                    needsBlock
                    callsBlock
                    deadlinesBlock
                    activeBlock
                }
                .padding(20)
            }
            .linenScreen()
            .navigationDestination(for: Project.self) { ProjectRoomView(project: $0, studio: true) }
            .navigationDestination(for: AppRequest.self) { RequestDetailView(request: $0) { await data.load() } }
            .task { await data.load() }
            .refreshable { await data.load() }
        }
    }

    /// One ledger, three equal columns.
    private var moneyStrip: some View {
        let month = data.paidByMonth.last?.1 ?? 0
        return HStack(alignment: .top, spacing: 0) {
            stat("This month", Fmt.money(month), data.growth.map { ($0 >= 0 ? "+" : "") + "\(Int(($0 * 100).rounded()))% vs last" } ?? "paid in", tint: (data.growth ?? 0) < 0 ? Theme.clay : Theme.moss)
            Rectangle().fill(Theme.hairline).frame(width: 1)
            stat("Plans", Fmt.money(data.mrr), "a month", tint: Theme.graphite)
            Rectangle().fill(Theme.hairline).frame(width: 1)
            stat("Owed", Fmt.money(data.outstanding), "to collect", tint: Theme.graphite)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.hairline))
    }

    private func stat(_ label: String, _ value: String, _ sub: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Eyebrow(text: label).lineLimit(1).minimumScaleFactor(0.8)
            Text(value).font(Theme.serif(26)).lineLimit(1).minimumScaleFactor(0.6).monospacedDigit()
                .contentTransition(.numericText())
            Text(sub).font(Theme.sans(11, weight: .medium)).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
    }

    @ViewBuilder private var needsBlock: some View {
        let items = data.needs
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Eyebrow(text: "Needs you")
                Spacer()
                if !items.isEmpty {
                    Text("\(items.count)").font(Theme.sans(12, weight: .semibold)).foregroundStyle(Theme.linen)
                        .padding(.horizontal, 8).padding(.vertical, 2).background(Theme.clay, in: Capsule())
                }
            }
            if data.loaded && items.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Nothing waiting on you.").font(Theme.serif(22, italic: true))
                    Text("New requests, messages, and approvals show up here.").font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                }
                .padding(.vertical, 6)
            }
            ForEach(items) { item in
                Group {
                    if let p = item.project { NavigationLink(value: p) { needRow(item) } }
                    else if let r = item.request { NavigationLink(value: r) { needRow(item) } }
                    else { needRow(item) }
                }.buttonStyle(.plain)
                if item != items.last { Divider().overlay(Theme.hairline) }
            }
        }
        .card()
    }

    private func needRow(_ item: StudioData.Item) -> some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 1.5).fill(item.urgent ? Theme.clay : Theme.sand).frame(width: 3, height: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.kind.uppercased()).font(Theme.sans(10, weight: .semibold)).tracking(0.8)
                    .foregroundStyle(item.urgent ? Theme.clay : Theme.graphite)
                Text(item.title).font(Theme.sans(15, weight: .semibold)).lineLimit(1)
                Text(item.detail).font(Theme.sans(13)).foregroundStyle(Theme.graphite).lineLimit(1)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.sand)
        }
        .padding(.vertical, 4)
        .foregroundStyle(Theme.ink)
        .contentShape(Rectangle())
    }

    @ViewBuilder private var callsBlock: some View {
        if !data.upcomingCalls.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Eyebrow(text: "Calls this week")
                ForEach(data.upcomingCalls) { m in
                    NavigationLink { MeetingDetailView(meeting: m, studio: true) { await data.load() } } label: { MeetingRow(meeting: m, showClient: true) }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder private var deadlinesBlock: some View {
        let list = data.deadlines
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Eyebrow(text: "Deadlines, next two weeks")
                ForEach(list) { d in
                    let late = Day.until(d.date) < 0
                    HStack(spacing: 12) {
                        VStack(spacing: 0) {
                            Text(d.date.formatted(.dateTime.month(.abbreviated))).font(Theme.sans(10, weight: .semibold)).textCase(.uppercase)
                            Text(d.date.formatted(.dateTime.day())).font(Theme.serif(20))
                        }
                        .frame(width: 40, height: 44)
                        .background(late ? Theme.clay : Theme.linen, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .foregroundStyle(late ? Theme.linen : Theme.ink)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(d.title).font(Theme.sans(15, weight: .semibold))
                            Text("\(d.detail) · \(late ? "overdue" : Day.label(d.date))").font(Theme.sans(12)).foregroundStyle(late ? Theme.clay : Theme.graphite)
                        }
                        Spacer()
                    }
                    if d != list.last { Divider().overlay(Theme.hairline) }
                }
            }
            .card()
        }
    }

    @ViewBuilder private var activeBlock: some View {
        let active = data.projects.filter { [.onboarding, .building, .testing].contains($0.stageInfo) }
        if !active.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Eyebrow(text: "In progress")
                ForEach(active) { p in
                    NavigationLink(value: p) { ProjectRow(project: p, progress: data.progress(p)) }.buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: Money

struct MoneyView: View {
    @State private var data = StudioData()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SectionTitle(upright: "Money and", italic: "growth", size: 38).padding(.top, 8)
                    chart
                    // A ledger: two columns of figures, hairlines between rows.
                    let late = data.charges.contains(where: \.isLate)
                    let rows: [[(String, String, String?, Bool)]] = [
                        [("Collected, all time", Fmt.money(data.collected), nil, false),
                         ("Owed to you", Fmt.money(data.outstanding), late ? "some late" : "none late", late)],
                        [("Monthly plans", Fmt.money(data.mrr), "\(Fmt.money(data.mrr * 12)) a year", false),
                         ("Booked work", Fmt.money(data.booked), "projects + extras", false)],
                        [("Average project", Fmt.money(data.averageProject), nil, false),
                         ("Active clients", "\(data.projects.filter { $0.stageInfo != .closed && $0.agreementSignedAt != nil }.count)", nil, false)],
                        [("Requests won", data.winRate.map { "\(Int(($0 * 100).rounded()))%" } ?? "–", "of decided requests", false),
                         ("On time", data.onTime.map { "\(Int(($0 * 100).rounded()))%" } ?? "–", "checkpoints by target", false)],
                    ]
                    VStack(spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { i, pair in
                            HStack(alignment: .top, spacing: 0) {
                                tile(pair[0].0, pair[0].1, pair[0].2, alert: pair[0].3)
                                Rectangle().fill(Theme.hairline).frame(width: 1)
                                tile(pair[1].0, pair[1].1, pair[1].2, alert: pair[1].3)
                            }
                            .fixedSize(horizontal: false, vertical: true)
                            if i < rows.count - 1 { Rectangle().fill(Theme.hairline).frame(height: 1) }
                        }
                    }
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.hairline))
                    byProject
                    Text("Collected counts payments you've marked paid. Monthly plans are counted from each plan's start date until Stripe is connected.")
                        .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                }
                .padding(20)
            }
            .linenScreen()
            .navigationDestination(for: Project.self) { ProjectRoomView(project: $0, studio: true) }
            .task { await data.load() }
            .refreshable { await data.load() }
        }
    }

    private var chart: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Eyebrow(text: "Paid each month")
                Spacer()
                if let g = data.growth {
                    Label("\(g >= 0 ? "+" : "")\(Int((g * 100).rounded()))% vs last month", systemImage: g >= 0 ? "arrow.up.right" : "arrow.down.right")
                        .font(Theme.sans(12, weight: .semibold)).foregroundStyle(g >= 0 ? Theme.moss : Theme.clay)
                }
            }
            Chart(data.paidByMonth, id: \.0) { m in
                BarMark(x: .value("Month", m.0, unit: .month), y: .value("Paid", m.1))
                    .foregroundStyle(Calendar.current.isDate(m.0, equalTo: Date(), toGranularity: .month) ? Theme.ink : Theme.sand)
                    .cornerRadius(6)
            }
            .chartXAxis { AxisMarks(values: .stride(by: .month)) { _ in AxisValueLabel(format: .dateTime.month(.abbreviated)) } }
            .chartYAxis { AxisMarks(position: .leading) { v in AxisGridLine().foregroundStyle(Theme.hairline); AxisValueLabel { if let n = v.as(Int.self) { Text(n >= 1000 ? "$" + (Double(n) / 1000).formatted(.number.precision(.fractionLength(0...1))) + "k" : "$\(n)") } } } }
            .frame(height: 180)
        }
        .card()
    }

    private func tile(_ label: String, _ value: String, _ sub: String?, alert: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Eyebrow(text: label).lineLimit(1).minimumScaleFactor(0.8)
            Text(value).font(Theme.serif(28)).foregroundStyle(alert ? Theme.clay : Theme.ink).lineLimit(1).minimumScaleFactor(0.7).monospacedDigit()
            if let sub { Text(sub).font(Theme.sans(11)).foregroundStyle(Theme.graphite).lineLimit(1) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
    }

    @ViewBuilder private var byProject: some View {
        let list = data.projects.filter { $0.agreementSignedAt != nil }
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Eyebrow(text: "By project")
                ForEach(list) { p in
                    let extras = data.charges.filter { $0.projectId == p.id }
                    let paid = (p.depositPaidAt != nil ? p.depositAmount : 0) + (p.finalPaidAt != nil ? p.finalAmount : 0) + extras.filter { $0.paidAt != nil }.reduce(0) { $0 + $1.amount }
                    let total = (p.quoteSetup ?? 0) + extras.reduce(0) { $0 + $1.amount }
                    NavigationLink(value: p) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(p.business).font(Theme.sans(15, weight: .semibold))
                                Spacer()
                                Text("\(Fmt.money(paid)) of \(Fmt.money(total))").font(Theme.sans(13, weight: .medium))
                            }
                            ProgressView(value: total == 0 ? 0 : Double(paid) / Double(total)).tint(Theme.moss)
                            HStack {
                                Text(p.due.map { "Launch target \(Fmt.day($0))" } ?? p.stageInfo.label).font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                                Spacer()
                                if (p.quoteMonthly ?? 0) > 0 { Text("+ \(Fmt.money(p.quoteMonthly))/mo").font(Theme.sans(12)).foregroundStyle(Theme.graphite) }
                            }
                        }
                        .foregroundStyle(Theme.ink)
                    }.buttonStyle(.plain)
                    if p.id != list.last?.id { Divider().overlay(Theme.hairline) }
                }
            }
            .card()
        }
    }
}
