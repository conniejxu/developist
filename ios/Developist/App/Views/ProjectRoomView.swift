import SwiftUI
import UIKit
import CoreText

/// One project, for the client and for the studio. The studio sees the same room plus editing.
struct ProjectRoomView: View {
    @State private var store: ProjectStore
    @State private var editing = false
    @State private var openUpdate = false
    @State private var asked = false
    @State private var demoDest: RoomDest?
    @State private var demoShown = false

    init(project: Project, studio: Bool) {
        _store = State(initialValue: ProjectStore(project: project, studio: studio))
    }

    private var p: Project { store.project }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                NeedsCard(items: store.studio ? store.studioOwes : store.needsClient, studio: store.studio)
                ProgressCard(progress: store.progress, studio: store.studio,
                             onAskUpdate: { Task { try? await store.askForUpdate(); asked = true } },
                             onPostUpdate: { openUpdate = true })
                if asked {
                    Label("Sent. We'll reply here and you'll get a notification.", systemImage: "paperplane")
                        .font(Theme.sans(13)).foregroundStyle(Theme.moss)
                }
                links
                if let m = store.nextMeeting { NextCallCard(meeting: m) }
                RoomGroup(title: "The work") {
                    NavigationLink(value: RoomDest.checkpoints) {
                        RoomLine(title: "Checkpoints", detail: checkpointStatus,
                                 alert: !store.studio && store.checkpoints.contains(where: \.needsClient))
                    }
                    NavigationLink(value: RoomDest.changes) {
                        RoomLine(title: "Changes and extras", detail: changeStatus,
                                 alert: store.studio ? store.changes.contains { $0.status == "requested" } : store.changes.contains { $0.status == "quoted" })
                    }
                    NavigationLink { MessagesView(store: store) } label: {
                        RoomLine(title: "Messages and updates",
                                 detail: store.messages.last.map { String($0.body.prefix(60)) } ?? "Ask us anything", alert: false)
                    }
                    NavigationLink(value: RoomDest.calls) {
                        RoomLine(title: "Calls and notes", detail: callStatus, alert: false, last: true)
                    }
                }
                RoomGroup(title: "Money and paperwork") {
                    NavigationLink { ProposalView(store: store) } label: {
                        RoomLine(title: "Proposal and contract", detail: agreementStatus, alert: needsSignature)
                    }
                    NavigationLink(value: RoomDest.payments) {
                        RoomLine(title: "Payments", detail: paymentStatus, alert: paymentDue)
                    }
                    NavigationLink(value: RoomDest.plan) {
                        RoomLine(title: "Monthly plan", detail: planStatus, alert: false, last: true)
                    }
                }
                RoomGroup(title: "From you") {
                    NavigationLink { ChecklistView(store: store) } label: {
                        RoomLine(title: "Checklist", detail: checklistStatus, alert: !store.studio && openClientTasks > 0)
                    }
                    NavigationLink { FilesView(store: store) } label: {
                        RoomLine(title: "Brand files and uploads",
                                 detail: store.files.isEmpty ? "Logo, colors, photos, copy" : "\(store.files.count) file\(store.files.count == 1 ? "" : "s")",
                                 alert: false)
                    }
                    NavigationLink { TeamView(store: store) } label: {
                        RoomLine(title: "Team and how we talk", detail: teamStatus, alert: false, last: true)
                    }
                }
                if let error = store.error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
            }
            .buttonStyle(.plain)
            .padding(20)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if store.studio {
                ToolbarItem(placement: .primaryAction) { Button("Edit") { editing = true } }
            }
        }
        .sheet(isPresented: $editing) { ProjectEditorView(store: store) }
        .navigationDestination(isPresented: $openUpdate) { MessagesView(store: store, startAsUpdate: true) }
        .navigationDestination(for: RoomDest.self) { destination($0) }
        .navigationDestination(item: $demoDest) { destination($0) }
        .onAppear { if demoDest == nil, let d = Demo.screenDest, !demoShown { demoShown = true; demoDest = d } }
        .task { await store.load() }
        .refreshable { await store.load() }
    }

    @ViewBuilder private func destination(_ d: RoomDest) -> some View {
            switch d {
            case .checkpoints: CheckpointsView(store: store)
            case .checkpoint(let id): CheckpointDetailView(store: store, id: id)
            case .changes: ChangesView(store: store)
            case .change(let id): ChangeDetailView(store: store, id: id)
            case .payments: PaymentsView(store: store)
            case .proposal: ProposalView(store: store)
            case .checklist: ChecklistView(store: store)
            case .plan: PlanView(store: store)
            case .calls: MeetingsView(store: store)
            case .handoff: HandoffView(store: store)
            case .team: TeamView(store: store)
            case .meeting(let id):
                if let m = store.meetings.first(where: { $0.id == id }) {
                    MeetingDetailView(meeting: m, studio: store.studio) { await store.load() }
                } else { ProgressView().task { await store.load() } }
            }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: store.studio ? "\(p.clientName) · \(p.clientEmail)" : "Your project")
            SectionTitle(upright: p.business + ",", italic: p.package ?? "your app", size: 36)
            HStack(spacing: 6) {
                if let due = p.due, p.stageInfo != .launched && p.stageInfo != .closed {
                    Pill(text: "Launch target \(due.formatted(.dateTime.month(.abbreviated).day()))", symbol: "flag")
                } else if let t = p.timeline {
                    Text("\(p.stageInfo.label) · usually \(t)").font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                }
                if p.rush == true { HStack(spacing: 0) { Pill(text: "Rush", symbol: "bolt"); InfoButton(topic: .rush) } }
                if store.studio, let badge = store.talk.badge { Pill(text: badge, symbol: store.talk == .messages ? "text.bubble" : "phone") }
            }
        }
        .padding(.top, 4)
    }


    @ViewBuilder private var links: some View {
        let items: [(String, String, String?)] = [("Try the test version", "iphone", p.testLink), ("See it live", "arrow.up.right.square", p.liveLink)]
        let present = items.compactMap { item -> (String, String, URL)? in
            guard let s = item.2, let url = URL(string: s), !s.isEmpty else { return nil }
            return (item.0, item.1, url)
        }
        if !present.isEmpty {
            HStack(spacing: 10) {
                ForEach(present, id: \.0) { item in
                    Link(destination: item.2) { Label(item.0, systemImage: item.1) }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
        }
    }

    private var teamStatus: String {
        let n = store.members.count + 1
        let people = n == 1 ? "Just \(store.isMainClient ? "you" : p.clientName)" : "\(n) people"
        return "\(people) · \(store.talk.label)"
    }

    private var needsSignature: Bool { !store.studio && store.canApprove && p.agreementText != nil && p.agreementSignedAt == nil }
    private var agreementStatus: String {
        if let at = p.agreementSignedAt { return "Signed \(Fmt.day(at))" }
        if p.agreementText != nil { return store.studio ? "Sent, waiting for signature" : "Ready for you to sign" }
        return store.studio ? "Agreement not sent yet" : "\(Fmt.money(p.quoteSetup)) setup + \(Fmt.money(p.quoteMonthly))/mo"
    }
    private var paymentDue: Bool {
        if store.studio { return store.charges.contains(where: \.isLate) }
        return (p.depositLink?.isEmpty == false && p.depositPaidAt == nil) || (p.finalLink?.isEmpty == false && p.finalPaidAt == nil)
            || store.charges.contains { $0.paidAt == nil && $0.link?.isEmpty == false }
    }
    private var paymentStatus: String {
        let paid = [p.depositPaidAt, p.finalPaidAt].compactMap { $0 }.count
        if p.monthlyStartedAt != nil { return "Setup paid, monthly plan active" }
        if let late = store.charges.first(where: \.isLate) { return "\(late.label) is past due" }
        if paid == 2 { return "Setup paid in full" }
        if paid == 1 { return "Deposit paid" }
        return paymentDue ? "Deposit ready to pay" : "Nothing due yet"
    }
    private var checkpointStatus: String {
        if store.checkpoints.isEmpty { return store.studio ? "Add the plan for this build" : "Starts with your build" }
        let done = store.checkpoints.filter { $0.state == .approved || $0.state == .done }.count
        if let waiting = store.checkpoints.first(where: \.needsClient) { return store.studio ? "\(waiting.title): waiting on client" : "\(waiting.title) is ready for you" }
        return "\(done) of \(store.checkpoints.count) done"
    }
    private var changeStatus: String {
        let open = store.changes.filter(\.isOpen).count
        if let q = store.changes.first(where: { $0.status == "quoted" }), !store.studio { return "Price ready: \(q.title)" }
        if open > 0 { return "\(open) open" }
        return store.studio ? "No open requests" : "Ask for anything"
    }
    private var callStatus: String {
        if let m = store.nextMeeting { return "Next: " + m.startsAt.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute()) }
        let notes = store.meetings.filter(\.hasNotes).count
        return notes > 0 ? "\(notes) call\(notes == 1 ? "" : "s") with notes" : (store.studio ? "No calls yet" : "Book a time with us")
    }
    private var planStatus: String {
        switch p.plan {
        case .active: "\(Fmt.money(p.quoteMonthly))/mo, active"
        case .cancelRequested: "Ends \(p.planEnds.map(Fmt.day) ?? "soon")"
        case .canceled: "Ended"
        case .paused: "Paused"
        case .none: "\(Fmt.money(p.quoteMonthly))/mo after launch"
        }
    }
    private var openClientTasks: Int { store.tasks.filter { $0.isClient && !$0.isDone }.count }
    private var checklistStatus: String {
        let done = store.tasks.filter(\.isDone).count
        if store.tasks.isEmpty { return "No tasks yet" }
        return "\(done) of \(store.tasks.count) done" + (openClientTasks > 0 && !store.studio ? ", \(openClientTasks) for you" : "")
    }
}

/// A titled group of rows in one card.
struct RoomGroup<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: title).padding(.leading, 4)
            VStack(spacing: 0) { content }
                .padding(.horizontal, 16)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.hairline))
        }
        .padding(.top, 6)
    }
}

/// One row in a RoomGroup: title, a status line, a dot when it needs you.
struct RoomLine: View {
    let title: String
    let detail: String
    let alert: Bool
    var last = false

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Theme.sans(15, weight: .semibold))
                Text(detail).font(Theme.sans(13)).foregroundStyle(alert ? Theme.clay : Theme.graphite).lineLimit(1)
            }
            Spacer(minLength: 8)
            if alert { Circle().fill(Theme.clay).frame(width: 7, height: 7) }
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.sand)
        }
        .foregroundStyle(Theme.ink)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { if !last { Rectangle().fill(Theme.hairline).frame(height: 1) } }
    }
}

struct RoomRow: View {
    let symbol: String
    let title: String
    let detail: String
    let alert: Bool

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: 18)).frame(width: 40, height: 40)
                .background(Theme.linen, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Theme.sans(15, weight: .semibold))
                Text(detail).font(Theme.sans(13)).foregroundStyle(alert ? Theme.clay : Theme.graphite).lineLimit(1)
            }
            Spacer()
            if alert { Circle().fill(Theme.clay).frame(width: 8, height: 8) }
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.graphite)
        }
        .foregroundStyle(Theme.ink)
        .card()
    }
}

// MARK: Proposal and contract

struct ProposalView: View {
    let store: ProjectStore
    @State private var signName = ""
    @State private var busy = false
    @State private var error: String?
    private var p: Project { store.project }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SectionTitle(upright: "Your", italic: "proposal", size: 36)
                VStack(alignment: .leading, spacing: 10) {
                    Eyebrow(text: p.package ?? "Scope")
                    Text(p.scope ?? "We're writing your proposal now.").font(Theme.sans(15))
                    if let t = p.timeline { Text("Timeline: \(t)").font(Theme.sans(14, weight: .medium)) }
                }.card()
                VStack(alignment: .leading, spacing: 6) {
                    Eyebrow(text: "Price")
                    Text("\(Fmt.money(p.quoteSetup)) setup").font(Theme.serif(30))
                    Text("+ \(Fmt.money(p.quoteMonthly)) a month after launch").font(Theme.sans(15, weight: .medium))
                    Text("\(Fmt.money(p.depositAmount)) to start, \(Fmt.money(p.finalAmount)) at launch.\(p.founding == true ? " Founding client price." : "")")
                        .font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                }.card()

                if let text = p.agreementText {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Eyebrow(text: "Agreement · version \(p.agreementVersion ?? "")")
                            Spacer()
                            ShareLink(item: AgreementPDF.make(text: text, project: p)) {
                                Image(systemName: "square.and.arrow.up")
                            }
                        }
                        ScrollView { Text(text).font(Theme.sans(13)).textSelection(.enabled) }
                            .frame(maxHeight: 360)
                    }.card()
                    if let at = p.agreementSignedAt {
                        Label("Signed by \(p.agreementSignedName ?? "") on \(Fmt.day(at))", systemImage: "checkmark.seal")
                            .font(Theme.sans(15, weight: .medium)).foregroundStyle(Theme.moss)
                    } else if !store.studio && !store.canApprove {
                        OwnerOnlyNote(store: store, what: "sign the agreement")
                    } else if !store.studio {
                        VStack(alignment: .leading, spacing: 10) {
                            Field(label: "Type your full name to sign", text: $signName)
                                .textContentType(.name)
                            Text("Typing your name and tapping Sign is your electronic signature, on behalf of \(p.business).")
                                .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                            if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
                            Button(busy ? "Signing..." : "Sign the agreement") { Task { await sign() } }
                                .buttonStyle(PrimaryButtonStyle())
                                .disabled(signName.trimmed.count < 2 || busy)
                        }
                    } else {
                        Text("Waiting for \(p.clientName) to sign.").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                    }
                } else {
                    Text(store.studio ? "Send the agreement from Edit when the proposal is ready." : "Your agreement will appear here when it's ready to sign.")
                        .font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                }
            }
            .padding(20)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
    }

    private func sign() async {
        busy = true; error = nil; defer { busy = false }
        do { try await store.sign(name: signName.trimmed) } catch { self.error = error.localizedDescription }
    }
}

/// A simple PDF of the agreement so clients can keep a copy.
enum AgreementPDF {
    static func make(text: String, project: Project) -> URL {
        var body = text
        if let at = project.agreementSignedAt {
            body += "\n\nSigned electronically by \(project.agreementSignedName ?? "") on \(at.formatted(date: .long, time: .shortened))."
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("The Developist agreement - \(project.business).pdf")
        let page = CGRect(x: 0, y: 0, width: 612, height: 792)
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        let attrs: [NSAttributedString.Key: Any] = [.font: UIFont(name: "Inter-Regular", size: 10) ?? .systemFont(ofSize: 10)]
        let string = NSAttributedString(string: body, attributes: attrs)
        let setter = CTFramesetterCreateWithAttributedString(string)
        let data = renderer.pdfData { ctx in
            var start = 0
            while start < string.length {
                ctx.beginPage()
                let cg = ctx.cgContext
                cg.translateBy(x: 0, y: page.height); cg.scaleBy(x: 1, y: -1)
                let path = CGPath(rect: page.insetBy(dx: 54, dy: 60), transform: nil)
                let frame = CTFramesetterCreateFrame(setter, CFRange(location: start, length: 0), path, nil)
                CTFrameDraw(frame, cg)
                let visible = CTFrameGetVisibleStringRange(frame)
                if visible.length == 0 { break }
                start += visible.length
            }
        }
        try? data.write(to: url)
        return url
    }
}

