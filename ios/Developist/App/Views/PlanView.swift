import SwiftUI

// MARK: Payments, with what each one paid for

struct PaymentsView: View {
    let store: ProjectStore
    @State private var adding = false
    private var p: Project { store.project }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    SectionTitle(upright: store.studio ? "" : "Your", italic: "payments", size: 36)
                    InfoButton(topic: .payments)
                }
                summary
                PaymentRow(title: "Deposit", note: p.depositPaidAt != nil ? "Paid for: design and the start of your build" : "Half of setup. Starts your build.",
                           amount: p.depositAmount, link: p.depositLink, paidAt: p.depositPaidAt, studio: store.studio)
                PaymentRow(title: "Final payment", note: p.finalPaidAt != nil ? "Paid for: launch, and the code is yours" : "The rest of setup. Unlocks launch and handoff.",
                           amount: p.finalAmount, link: p.finalLink, paidAt: p.finalPaidAt, studio: store.studio)
                ForEach(store.charges) { c in
                    PaymentRow(title: c.label, note: c.unlocks ?? (c.due.map { "Due \(Fmt.day($0))" } ?? ""), amount: c.amount,
                               link: c.link, paidAt: c.paidAt, studio: store.studio, late: c.isLate)
                        .contextMenu {
                            if store.studio {
                                Button(c.paidAt == nil ? "Mark paid" : "Mark unpaid") {
                                    Task { try? await store.updateCharge(c, ["paid_at": c.paidAt == nil ? API.iso(Date()) : NSNull()]) }
                                }
                            }
                        }
                }
                PaymentRow(title: "Monthly plan", note: p.monthlyStartedAt != nil ? "Keeps your app running and up to date" : "\(Fmt.money(p.quoteMonthly)) a month, starting at launch",
                           amount: p.quoteMonthly ?? 0, link: p.monthlyLink, paidAt: p.monthlyStartedAt, studio: store.studio, paidLabel: "Active since")
                if store.studio {
                    Button { adding = true } label: { Label("Add a charge", systemImage: "plus") }.buttonStyle(SecondaryButtonStyle())
                    Text("Long-press a charge to mark it paid. Approved extras are added here automatically.")
                        .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                }
                HStack(spacing: 2) {
                    Text("Payments are handled by Stripe in Safari, by card or bank transfer. Receipts are emailed to you.")
                        .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                    InfoButton(topic: .lateness)
                }
            }
            .padding(20)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $adding) { AddChargeSheet(store: store) }
    }

    /// Paid so far and what's next, so nothing is a surprise.
    private var summary: some View {
        let paid = (p.depositPaidAt != nil ? p.depositAmount : 0) + (p.finalPaidAt != nil ? p.finalAmount : 0)
            + store.charges.filter { $0.paidAt != nil }.reduce(0) { $0 + $1.amount }
        let total = (p.quoteSetup ?? 0) + store.charges.reduce(0) { $0 + $1.amount }
        let next: String = {
            if p.depositPaidAt == nil { return "Deposit, \(Fmt.money(p.depositAmount)), to start" }
            if let c = store.charges.first(where: { $0.paidAt == nil }) { return "\(c.label), \(Fmt.money(c.amount))\(c.due.map { ", due \(Day.label($0))" } ?? "")" }
            if p.finalPaidAt == nil { return "Final payment, \(Fmt.money(p.finalAmount)), when your app is ready to launch" }
            if p.plan == .active, let start = p.monthlyStartedAt { return "Monthly plan, \(Fmt.money(p.quoteMonthly)), on the \(Calendar.current.component(.day, from: start).ordinal) of each month" }
            return "Nothing due"
        }()
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(Fmt.money(paid)).font(Theme.serif(34))
                Text("of \(Fmt.money(total)) paid").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
            }
            ProgressView(value: total == 0 ? 0 : Double(paid) / Double(total)).tint(Theme.moss)
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "calendar").foregroundStyle(Theme.graphite)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Next").font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                    Text(next).font(Theme.sans(14, weight: .medium))
                }
            }
        }.card()
    }
}

extension Int {
    var ordinal: String {
        let f = NumberFormatter(); f.numberStyle = .ordinal
        return f.string(from: NSNumber(value: self)) ?? "\(self)"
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
    var late = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Theme.sans(16, weight: .semibold))
                    if !note.isEmpty { Text(note).font(Theme.sans(13)).foregroundStyle(Theme.graphite) }
                }
                Spacer()
                Text(Fmt.money(amount)).font(Theme.serif(26))
            }
            if let paidAt {
                Label("\(paidLabel) \(Fmt.day(paidAt))", systemImage: "checkmark.circle.fill")
                    .font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.moss)
            } else if let link, let url = URL(string: link), !link.isEmpty {
                if studio {
                    Text(late ? "Late. Send a reminder in Messages." : "Link sent, not paid yet").font(Theme.sans(13)).foregroundStyle(late ? Theme.clay : Theme.graphite)
                } else {
                    Link(destination: url) { Text("Pay \(Fmt.money(amount))") }.buttonStyle(PrimaryButtonStyle())
                    if late { Text("This one is past due. Work pauses after 7 days late.").font(Theme.sans(12)).foregroundStyle(Theme.clay) }
                }
            } else {
                Text(studio ? "No payment link yet." : "Not due yet").font(Theme.sans(13)).foregroundStyle(Theme.graphite)
            }
        }
        .card()
    }
}

struct AddChargeSheet: View {
    let store: ProjectStore
    @Environment(\.dismiss) private var dismiss
    @State private var label = ""
    @State private var unlocks = ""
    @State private var amount = ""
    @State private var due = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    @State private var link = ""
    @State private var kind = "extra"
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Picker("Kind", selection: $kind) { Text("Extra").tag("extra"); Text("Milestone").tag("milestone"); Text("Revenue share").tag("share"); Text("Other").tag("other") }
                TextField("Label (what the client sees)", text: $label)
                TextField("What it pays for", text: $unlocks)
                TextField("Amount $", text: $amount).keyboardType(.numberPad)
                DatePicker("Due", selection: $due, displayedComponents: .date)
                TextField("Stripe payment link", text: $link).keyboardType(.URL).textInputAutocapitalization(.never)
                if let error { Text(error).foregroundStyle(Theme.clay) }
            }
            .navigationTitle("New charge").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            do { try await store.addCharge(label: label.trimmed, unlocks: unlocks, amount: Int(amount) ?? 0, due: due, link: link, kind: kind); dismiss() }
                            catch { self.error = error.localizedDescription }
                        }
                    }.disabled(label.trimmed.isEmpty || Int(amount) == nil)
                }
            }
        }
    }
}

// MARK: Monthly plan

struct PlanView: View {
    let store: ProjectStore
    @State private var confirmCancel = false
    @State private var switching = false
    @State private var busy = false
    @State private var error: String?
    @State private var done: String?
    @State private var explain = false
    private var p: Project { store.project }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline) {
                    SectionTitle(upright: store.studio ? "" : "Your", italic: "plan", size: 36)
                    InfoButton(topic: .membership)
                }
                status
                VStack(alignment: .leading, spacing: 8) {
                    Eyebrow(text: "Included every month")
                    ForEach(Explain.membership.bullets.prefix(6), id: \.self) { b in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.moss)
                            Text(b).font(Theme.sans(14)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    HStack(spacing: 2) {
                        Text("Not included: new features, screens, and redesigns.").font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                        InfoButton(topic: .extras)
                    }
                }.card()
                if p.connectorOn {
                    HStack(spacing: 2) { Label("Claude connector is on", systemImage: "link").font(Theme.sans(14, weight: .medium)); InfoButton(topic: .connector) }.card()
                }
                if let done { Label(done, systemImage: "checkmark.circle").font(Theme.sans(14)).foregroundStyle(Theme.moss) }
                if !store.studio { clientActions }
                if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
                if p.stageInfo == .launched || p.plan != .none || store.studio {
                    NavigationLink(value: RoomDest.handoff) {
                        RoomRow(symbol: "shippingbox", title: "Handoff", detail: handoffStatus, alert: false)
                    }.buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Cancel your monthly plan?", isPresented: $confirmCancel, titleVisibility: .visible) {
            Button("Cancel plan", role: .destructive) { Task { await cancel() } }
            Button("Keep my plan", role: .cancel) {}
        } message: {
            Text("It ends \(endDateText). You won't be charged after that. We'll hand over your code and help you move hosting within 30 days.")
        }
        .sheet(isPresented: $switching) { SwitchPlanSheet(store: store) }
        .sheet(isPresented: $explain) { ExplainSheet(topic: .membership).presentationDetents([.large]) }
        .onAppear { if Demo.screen == "explain" { explain = true } }
    }

    private var monthlyDay: Int { p.monthlyStartedAt.map { Calendar.current.component(.day, from: $0) } ?? 1 }

    /// The end of the month already paid for, or the end of the minimum, whichever is later.
    private var endDate: Date {
        let cal = Calendar.current
        var next = cal.date(from: DateComponents(year: cal.component(.year, from: Date()), month: cal.component(.month, from: Date()), day: monthlyDay)) ?? Date()
        if next <= cal.startOfDay(for: Date()) { next = cal.date(byAdding: .month, value: 1, to: next) ?? next }
        return max(next, p.minimumEnds ?? .distantPast)
    }
    private var endDateText: String { Fmt.day(endDate) }

    private var status: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(Fmt.money(p.quoteMonthly)).font(Theme.serif(36))
                Text("a month · \(p.package ?? "plan")").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
            }
            switch p.plan {
            case .active:
                Label("Active\(p.monthlyStartedAt.map { " since \(Fmt.day($0))" } ?? ""). Renews on the \(monthlyDay.ordinal).", systemImage: "checkmark.circle.fill")
                    .font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.moss)
                if let m = p.minimumEnds, Day.until(m) > 0 {
                    Text("3-month minimum ends \(Fmt.day(m)).").font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                }
            case .cancelRequested:
                Label("Cancels \(p.planEnds.map(Fmt.day) ?? "at the end of this month"). No more charges after that.", systemImage: "calendar.badge.minus")
                    .font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.clay)
            case .canceled:
                Label("Ended\(p.planEnds.map { " \(Fmt.day($0))" } ?? "")", systemImage: "xmark.circle").font(Theme.sans(14, weight: .medium))
            case .paused:
                Label("Paused for a late payment. Pay it to turn everything back on.", systemImage: "pause.circle").font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.clay)
            case .none:
                Text("Starts the day your app launches.").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
            }
            let mins = p.tweakMinutes ?? Explain.tweakMinutes(p.package)
            Text("Tweak time: \(mins >= 60 ? "\(mins / 60) hour\(mins >= 120 ? "s" : "")" : "\(mins) minutes") a month").font(Theme.sans(13)).foregroundStyle(Theme.graphite)
        }.card()
    }

    @ViewBuilder private var clientActions: some View {
        if !store.canApprove {
            OwnerOnlyNote(store: store, what: "change or cancel the plan")
        } else {
            ownerActions
        }
    }

    @ViewBuilder private var ownerActions: some View {
        VStack(spacing: 10) {
            Button("Change plan or add-ons") { switching = true }.buttonStyle(SecondaryButtonStyle())
            switch p.plan {
            case .active:
                let locked = (p.minimumEnds.map { Day.until($0) > 0 } ?? false)
                Button("Cancel plan") { confirmCancel = true }
                    .font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.clay).frame(maxWidth: .infinity).padding(.top, 4)
                HStack(spacing: 2) {
                    Text(locked ? "You can cancel now. It ends after your 3-month minimum." : "Cancel anytime. It ends at the end of the month you've paid for.")
                        .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                    InfoButton(topic: .cancel)
                }
            case .cancelRequested:
                Button(busy ? "Keeping..." : "Keep my plan") { Task { await keep() } }.buttonStyle(PrimaryButtonStyle()).disabled(busy)
            default: EmptyView()
            }
        }
    }

    private var handoffStatus: String {
        if let at = p.handoffDoneAt { return "Done \(Fmt.day(at))" + (p.warrantyUntil.flatMap(Day.parse).map { ", warranty until \(Fmt.day($0))" } ?? "") }
        let n = Handoff.steps.filter { p.handoff?[$0.key] != nil }.count
        return n == 0 ? "Starts after your final payment" : "\(n) of \(Handoff.steps.count) done"
    }

    private func cancel() async {
        busy = true; error = nil; defer { busy = false }
        do { try await store.requestChange(kind: "cancel", title: "Cancel monthly plan", detail: ""); done = "Done. Your plan ends \(store.project.planEnds.map(Fmt.day) ?? endDateText)." }
        catch { self.error = error.localizedDescription }
    }
    private func keep() async {
        busy = true; error = nil; defer { busy = false }
        do { try await store.keepPlan(); done = "Your plan continues. Nothing changed." } catch { self.error = error.localizedDescription }
    }
}

extension Project {
    var connectorOn: Bool { package == "Custom App" || (quoteMonthly ?? 0) > (Catalog.package(package)?.monthly ?? .max) }
}

struct SwitchPlanSheet: View {
    let store: ProjectStore
    @Environment(\.dismiss) private var dismiss
    @State private var choice = ""
    @State private var connector = false
    @State private var note = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    SectionTitle(upright: "Change your", italic: "plan", size: 32)
                    Text("Pick what you'd like. We'll confirm the new price before anything changes.").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                    ForEach(Catalog.packages) { pkg in
                        Button { choice = pkg.name } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(pkg.name + " plan").font(Theme.sans(15, weight: .semibold))
                                    Text("\(Fmt.money(pkg.monthly))\(pkg.fromPrice ? "+" : "") a month · \(Explain.tweakMinutes(pkg.name) >= 60 ? "\(Explain.tweakMinutes(pkg.name) / 60) hr" : "30 min") tweak time")
                                        .font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                                }
                                Spacer()
                                Image(systemName: choice == pkg.name ? "checkmark.circle.fill" : "circle")
                            }
                            .foregroundStyle(Theme.ink).card()
                        }.buttonStyle(.plain)
                    }
                    Toggle(isOn: $connector) {
                        HStack(spacing: 2) { Text("Claude connector (+$49/mo)").font(Theme.sans(15, weight: .medium)); InfoButton(topic: .connector) }
                    }.card()
                    Field(label: "Anything else?", text: $note, axis: .vertical)
                    if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
                    Button("Send request") { Task { await send() } }.buttonStyle(PrimaryButtonStyle()).disabled(choice.isEmpty && !connector && note.trimmed.isEmpty)
                }
                .padding(20)
            }
            .linenScreen()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }

    private func send() async {
        let title = [choice.isEmpty ? nil : "Switch to \(choice) plan", connector ? "Add the Claude connector" : nil].compactMap { $0 }.joined(separator: ", ")
        do {
            try await store.requestChange(kind: "plan", title: title.isEmpty ? "Plan question" : title, detail: note, plan: choice.isEmpty ? nil : choice)
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

// MARK: Handoff

struct HandoffView: View {
    let store: ProjectStore
    private var p: Project { store.project }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    SectionTitle(upright: "", italic: "Handoff", size: 36)
                    InfoButton(topic: .handoff)
                }
                Text(store.studio ? "Check each step as you go. The client sees this list too." : "Everything you need to own your app. We check each step off as it's done.")
                    .font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Handoff.steps) { step in
                        let doneOn = p.handoff?[step.key]
                        Button {
                            if store.studio { Task { try? await store.setHandoff(step.key, done: doneOn == nil) } }
                        } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: doneOn != nil ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 20)).foregroundStyle(doneOn != nil ? Theme.moss : Theme.graphite)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(step.title).font(Theme.sans(15, weight: .semibold))
                                    Text(doneOn.flatMap(Day.parse).map { "Done \(Fmt.day($0))" } ?? step.detail)
                                        .font(Theme.sans(13)).foregroundStyle(Theme.graphite).multilineTextAlignment(.leading)
                                }
                                Spacer()
                            }
                            .foregroundStyle(Theme.ink).padding(.vertical, 10)
                        }
                        .buttonStyle(.plain).disabled(!store.studio)
                        if step.key != Handoff.steps.last?.key { Divider().overlay(Theme.hairline) }
                    }
                }.card()
                if let w = p.warrantyUntil.flatMap(Day.parse) {
                    Label("Bug warranty until \(Fmt.day(w))", systemImage: "shield.checkered").font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.moss)
                }
            }
            .padding(20)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
    }
}
