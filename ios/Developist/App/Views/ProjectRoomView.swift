import SwiftUI
import UIKit
import CoreText

/// One project, for the client and for the studio. The studio sees the same room plus editing.
struct ProjectRoomView: View {
    @State private var store: ProjectStore
    @State private var editing = false
    @State private var openUpdate = false
    @State private var asked = false

    init(project: Project, studio: Bool) {
        _store = State(initialValue: ProjectStore(project: project, studio: studio))
    }

    private var p: Project { store.project }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                ProgressCard(progress: store.progress, studio: store.studio,
                             onAskUpdate: { Task { try? await store.askForUpdate(); asked = true } },
                             onPostUpdate: { openUpdate = true })
                if asked {
                    Label("Sent. We'll reply here and you'll get a notification.", systemImage: "paperplane")
                        .font(Theme.sans(13)).foregroundStyle(Theme.moss)
                }
                links
                NavigationLink { ProposalView(store: store) } label: {
                    RoomRow(symbol: "doc.text", title: "Proposal and contract", detail: agreementStatus, alert: needsSignature)
                }
                NavigationLink { PaymentsView(store: store) } label: {
                    RoomRow(symbol: "creditcard", title: "Payments", detail: paymentStatus, alert: paymentDue)
                }
                NavigationLink { ChecklistView(store: store) } label: {
                    RoomRow(symbol: "checklist", title: "Checklist", detail: checklistStatus, alert: !store.studio && openClientTasks > 0)
                }
                NavigationLink { FilesView(store: store) } label: {
                    RoomRow(symbol: "folder", title: "Brand files and uploads",
                            detail: store.files.isEmpty ? "Logo, colors, photos, copy" : "\(store.files.count) file\(store.files.count == 1 ? "" : "s")", alert: false)
                }
                NavigationLink { MessagesView(store: store) } label: {
                    RoomRow(symbol: "bubble.left.and.bubble.right", title: "Messages and updates",
                            detail: store.messages.last.map { String($0.body.prefix(60)) } ?? "Ask us anything", alert: false)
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
        .task { await store.load() }
        .refreshable { await store.load() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: store.studio ? "\(p.clientName) · \(p.clientEmail)" : "Your project")
            SectionTitle(upright: p.business + ",", italic: p.package ?? "your app", size: 36)
            if let t = p.timeline { Text("\(p.stageInfo.label) · usually \(t)").font(Theme.sans(13)).foregroundStyle(Theme.graphite) }
        }
        .padding(.top, 4)
    }


    @ViewBuilder private var links: some View {
        let items: [(String, String, String?)] = [("Try the test version", "iphone", p.testLink), ("See it live", "sparkles", p.liveLink)]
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

    private var needsSignature: Bool { !store.studio && p.agreementText != nil && p.agreementSignedAt == nil }
    private var agreementStatus: String {
        if let at = p.agreementSignedAt { return "Signed \(Fmt.day(at))" }
        if p.agreementText != nil { return store.studio ? "Sent, waiting for signature" : "Ready for you to sign" }
        return store.studio ? "Agreement not sent yet" : "\(Fmt.money(p.quoteSetup)) setup + \(Fmt.money(p.quoteMonthly))/mo"
    }
    private var paymentDue: Bool {
        guard !store.studio else { return false }
        return (p.depositLink?.isEmpty == false && p.depositPaidAt == nil) || (p.finalLink?.isEmpty == false && p.finalPaidAt == nil)
    }
    private var paymentStatus: String {
        let paid = [p.depositPaidAt, p.finalPaidAt].compactMap { $0 }.count
        if p.monthlyStartedAt != nil { return "Setup paid, monthly plan active" }
        if paid == 2 { return "Setup paid in full" }
        if paid == 1 { return "Deposit paid" }
        return paymentDue ? "Deposit ready to pay" : "Nothing due yet"
    }
    private var openClientTasks: Int { store.tasks.filter { $0.isClient && !$0.isDone }.count }
    private var checklistStatus: String {
        let done = store.tasks.filter(\.isDone).count
        if store.tasks.isEmpty { return "No tasks yet" }
        return "\(done) of \(store.tasks.count) done" + (openClientTasks > 0 && !store.studio ? ", \(openClientTasks) for you" : "")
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

// MARK: Payments

struct PaymentsView: View {
    let store: ProjectStore
    private var p: Project { store.project }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(upright: "Your", italic: "payments", size: 36)
                PaymentRow(title: "Deposit", note: "Half of setup, to start", amount: p.depositAmount, link: p.depositLink, paidAt: p.depositPaidAt, studio: store.studio)
                PaymentRow(title: "Final payment", note: "The rest of setup, at launch", amount: p.finalAmount, link: p.finalLink, paidAt: p.finalPaidAt, studio: store.studio)
                PaymentRow(title: "Monthly plan", note: "\(Fmt.money(p.quoteMonthly)) a month after launch", amount: p.quoteMonthly ?? 0,
                           link: p.monthlyLink, paidAt: p.monthlyStartedAt, studio: store.studio, paidLabel: "Active since")
                Text("Payments are handled securely by Stripe in Safari. Card or bank transfer. Receipts are emailed to you.")
                    .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
            }
            .padding(20)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PaymentRow: View {
    let title: String
    let note: String
    let amount: Int
    let link: String?
    let paidAt: Date?
    let studio: Bool
    var paidLabel = "Paid"

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Theme.sans(16, weight: .semibold))
                    Text(note).font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                }
                Spacer()
                Text(Fmt.money(amount)).font(Theme.serif(26))
            }
            if let paidAt {
                Label("\(paidLabel) \(Fmt.day(paidAt))", systemImage: "checkmark.circle.fill")
                    .font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.moss)
            } else if let link, let url = URL(string: link), !link.isEmpty {
                if studio {
                    Text("Link added, not paid yet").font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                } else {
                    Link(destination: url) { Text("Pay \(Fmt.money(amount))") }.buttonStyle(PrimaryButtonStyle())
                }
            } else {
                Text(studio ? "No payment link yet. Add one in Edit." : "Not due yet").font(Theme.sans(13)).foregroundStyle(Theme.graphite)
            }
        }
        .card()
    }
}
