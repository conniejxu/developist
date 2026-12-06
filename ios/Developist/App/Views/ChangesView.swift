import SwiftUI

/// Change requests: ideas, extras, and plan changes, each with a clear price and an Approve button.
struct ChangesView: View {
    let store: ProjectStore
    @State private var asking = false
    @State private var filter = "open"

    private var shown: [ChangeRequest] {
        filter == "open" ? store.changes.filter(\.isOpen) : store.changes
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    SectionTitle(upright: "Changes and", italic: "extras", size: 34)
                    InfoButton(topic: .changes)
                }
                Text(store.studio ? "Price each request, or mark it covered by their plan. Nothing paid happens until they approve."
                                  : "Send any idea or change. We'll tell you if your plan covers it or send a price first. Nothing is charged until you approve.")
                    .font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                if !store.studio {
                    Button { asking = true } label: { Label("Request a change", systemImage: "plus") }.buttonStyle(PrimaryButtonStyle())
                }
                Picker("", selection: $filter) {
                    Text("Open (\(store.changes.filter(\.isOpen).count))").tag("open")
                    Text("All").tag("all")
                }.pickerStyle(.segmented)
                if shown.isEmpty {
                    Text(filter == "open" ? "Nothing open." : "No requests yet.").font(Theme.sans(14)).foregroundStyle(Theme.graphite).padding(.top, 6)
                }
                ForEach(shown) { ch in
                    NavigationLink(value: RoomDest.change(ch.id)) { ChangeRow(ch: ch, studio: store.studio) }.buttonStyle(.plain)
                }
                HStack(spacing: 4) {
                    Text("What counts as an extra?").font(Theme.sans(13, weight: .medium))
                    InfoButton(topic: .extras)
                }.foregroundStyle(Theme.graphite)
            }
            .padding(20)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $asking) { NewChangeSheet(store: store) }
    }
}

struct ChangeRow: View {
    let ch: ChangeRequest
    let studio: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(ch.title).font(Theme.sans(16, weight: .semibold)).multilineTextAlignment(.leading)
                Spacer()
                if let price = ch.price, ch.status == "quoted" || ch.status == "approved" {
                    Text(price == 0 ? "Covered" : Fmt.money(price)).font(Theme.serif(22))
                }
            }
            HStack(spacing: 6) {
                Pill(text: ch.kindLabel)
                Pill(text: studio && ch.status == "requested" ? "Needs a price" : ch.statusLabel,
                     selected: (studio && ch.status == "requested") || (!studio && ch.status == "quoted"))
            }
            if let at = ch.createdAt { Text(Fmt.ago(at)).font(Theme.sans(12)).foregroundStyle(Theme.graphite) }
        }
        .foregroundStyle(Theme.ink)
        .card()
    }
}

struct NewChangeSheet: View {
    let store: ProjectStore
    @Environment(\.dismiss) private var dismiss
    @State private var kind = "feature"
    @State private var title = ""
    @State private var detail = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    SectionTitle(upright: "Request a", italic: "change", size: 32)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 2) { Text("What kind?").font(Theme.sans(13, weight: .medium)).foregroundStyle(Theme.graphite); InfoButton(topic: .extras) }
                        FlowLayout {
                            ForEach([("feature", "New feature"), ("screen", "New screen"), ("tweak", "Small tweak"), ("other", "Question or other")], id: \.0) { k in
                                Button { kind = k.0 } label: { Pill(text: k.1, selected: kind == k.0) }.buttonStyle(.plain)
                            }
                        }
                    }
                    Text(hint).font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                    Field(label: "Short title", text: $title, prompt: kind == "tweak" ? "Change the home banner photo" : "Add a wishlist")
                    Field(label: "Details", text: $detail, prompt: "What it should do, and why it matters to your customers", axis: .vertical)
                    if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
                    Button(busy ? "Sending..." : "Send request") { Task { await send() } }
                        .buttonStyle(PrimaryButtonStyle()).disabled(title.trimmed.isEmpty || busy)
                    Text("We reply within 1 business day. Nothing is charged until you approve a price.")
                        .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                }
                .padding(20)
            }
            .linenScreen()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }

    private var hint: String {
        switch kind {
        case "feature": "Something new the app can do. Usually $1,000 to $2,000+, priced before we start."
        case "screen": "A new page with its own layout. Usually $500."
        case "tweak": "Text, photos, colors, or small layout changes. Usually covered by your monthly tweak time."
        default: "Ask anything. We'll answer here."
        }
    }

    private func send() async {
        busy = true; error = nil; defer { busy = false }
        do { try await store.requestChange(kind: kind, title: title.trimmed, detail: detail.trimmed); dismiss() }
        catch { self.error = error.localizedDescription }
    }
}

struct ChangeDetailView: View {
    let store: ProjectStore
    let id: UUID
    @State private var busy = false
    @State private var error: String?
    @State private var done: String?
    // Studio quote
    @State private var size = "small"
    @State private var price = "500"
    @State private var days = "3"
    @State private var monthly = ""
    @State private var note = ""

    private var ch: ChangeRequest? { store.changes.first { $0.id == id } }

    var body: some View {
        ScrollView {
            if let ch {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Eyebrow(text: ch.kindLabel)
                        SectionTitle(upright: "", italic: ch.title, size: 32)
                        Pill(text: ch.statusLabel, selected: ch.isOpen)
                    }
                    if let d = ch.detail, !d.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Eyebrow(text: "What was asked")
                            Text(d).font(Theme.sans(15)).fixedSize(horizontal: false, vertical: true)
                        }.card()
                    }
                    if ch.status == "quoted" || ((ch.status == "approved" || ch.status == "done") && ch.kind != "cancel") { priceCard(ch) }
                    history(ch)
                    if let done { Label(done, systemImage: "checkmark.circle").font(Theme.sans(14)).foregroundStyle(Theme.moss) }
                    if !store.studio && ch.status == "quoted" {
                        if store.canApprove {
                            Button(busy ? "Approving..." : "Approve \(Fmt.money(ch.price))") { Task { await decide(ch, true) } }
                                .buttonStyle(PrimaryButtonStyle(color: Theme.moss)).disabled(busy)
                            Button("No thanks") { Task { await decide(ch, false) } }.buttonStyle(SecondaryButtonStyle())
                            Text("Approving adds it to your project. It's billed when it's delivered, due 7 days after.")
                                .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                        } else {
                            OwnerOnlyNote(store: store, what: "approve this price")
                        }
                    }
                    if store.studio && ch.status == "requested" { quoteForm(ch) }
                    if store.studio && ch.status == "approved" && ch.kind != "cancel" {
                        Button("Mark delivered") { Task { try? await store.setChange(ch, status: "done") } }.buttonStyle(SecondaryButtonStyle())
                    }
                    if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ProgressView().frame(maxWidth: .infinity).padding(.top, 60)
            }
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Every step this request went through, with dates.
    private func history(_ ch: ChangeRequest) -> some View {
        let who = ch.requestedBy.map { $0 == API.shared.email ? "you" : $0 } ?? "the client"
        var steps: [(String, String, Bool)] = [("Requested", "\(ch.createdAt.map(Fmt.day) ?? "") by \(who)", true)]
        switch ch.status {
        case "requested": steps.append(("Answer from the studio", "Within 1 business day", false))
        case "quoted": steps.append(("Priced", ch.quotedAt.map(Fmt.day) ?? "", true)); steps.append(("Your OK", "Nothing happens until you approve", false))
        case "approved": steps.append(("Approved", ch.decidedAt.map(Fmt.day) ?? "", true)); steps.append(("Delivered", "In progress", false))
        case "done":
            steps.append(((ch.price ?? 0) == 0 ? "Covered by the plan" : "Approved", (ch.decidedAt ?? ch.quotedAt).map(Fmt.day) ?? "", true))
            steps.append(("Delivered", "Done", true))
        case "declined": steps.append(("Declined", ch.decidedAt.map(Fmt.day) ?? "", true))
        case "withdrawn": steps.append(("Withdrawn", ch.decidedAt.map(Fmt.day) ?? "", true))
        default: break
        }
        return VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: "History")
            ForEach(Array(steps.enumerated()), id: \.offset) { _, s in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: s.2 ? "checkmark.circle.fill" : "circle").font(.system(size: 15))
                        .foregroundStyle(s.2 ? Theme.ink : Theme.sand)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(s.0).font(Theme.sans(14, weight: .medium))
                        if !s.1.isEmpty { Text(s.1).font(Theme.sans(12)).foregroundStyle(Theme.graphite) }
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .card()
    }

    private func priceCard(_ ch: ChangeRequest) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Eyebrow(text: "Price")
            Text((ch.price ?? 0) == 0 ? "Covered by your plan" : Fmt.money(ch.price)).font(Theme.serif(30))
                .fixedSize(horizontal: false, vertical: true)
            if let m = ch.monthly { Text("Monthly plan becomes \(Fmt.money(m))").font(Theme.sans(14, weight: .medium)) }
            if let d = ch.days, d > 0 { Text("Adds about \(d) working day\(d == 1 ? "" : "s")").font(Theme.sans(13)).foregroundStyle(Theme.graphite) }
            if let s = ch.size { Text("Size: \(s.capitalized)").font(Theme.sans(13)).foregroundStyle(Theme.graphite) }
            if (ch.price ?? 0) == 0 { Text("Used your monthly tweak time. No charge.").font(Theme.sans(13)).foregroundStyle(Theme.graphite) }
        }.card()
    }

    @ViewBuilder private func quoteForm(_ ch: ChangeRequest) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 2) { Eyebrow(text: "Your answer"); InfoButton(topic: .extras) }
            Button("Covered by their plan") { Task { await quote(ch, covered: true) } }.buttonStyle(SecondaryButtonStyle())
            Picker("Size", selection: $size) {
                Text("Small").tag("small"); Text("Medium").tag("medium"); Text("Large").tag("large"); Text("Custom").tag("custom")
            }
            .pickerStyle(.segmented)
            .onChange(of: size) { _, s in price = s == "small" ? "500" : s == "medium" ? "1000" : s == "large" ? "2000" : price; days = s == "small" ? "3" : s == "medium" ? "7" : "14" }
            HStack {
                Field(label: "Price $", text: $price, keyboard: .numberPad)
                Field(label: "Adds days", text: $days, keyboard: .numberPad)
            }
            if ch.kind == "plan" { Field(label: "New monthly $ (plan changes)", text: $monthly, keyboard: .numberPad) }
            Field(label: "Note to client (optional)", text: $note, axis: .vertical)
            Button("Send price") { Task { await quote(ch, covered: false) } }.buttonStyle(PrimaryButtonStyle())
                .disabled(Int(price) == nil)
            Button("Decline") { Task { try? await store.setChange(ch, status: "declined") } }
                .font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.clay).frame(maxWidth: .infinity)
        }.card()
    }

    private func quote(_ ch: ChangeRequest, covered: Bool) async {
        do {
            try await store.quote(ch, size: size, price: Int(price) ?? 0, days: Int(days), monthly: Int(monthly), covered: covered, note: note)
            done = covered ? "Marked covered. They'll get a notification." : "Price sent. They'll get a notification."
        } catch { self.error = error.localizedDescription }
    }

    private func decide(_ ch: ChangeRequest, _ approve: Bool) async {
        busy = true; defer { busy = false }
        do { try await store.decideChange(ch, approve: approve); done = approve ? "Approved. We'll get started." : "Declined. Nothing was charged." }
        catch { self.error = error.localizedDescription }
    }
}
