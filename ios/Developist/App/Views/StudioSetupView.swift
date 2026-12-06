import SwiftUI

/// A studio's own setup: name and color, prices, agreement, team, plan and payments.
/// Every studio on The Developist (including The Developist itself) edits itself here.
struct StudioSetupView: View {
    @State private var studios = Studios.shared
    @State private var draft: Studio = Studios.shared.current
    @State private var ownPrices = Studios.shared.current.packages?.isEmpty == false
    @State private var packages: [StudioPackage] = []
    @State private var hourlyText = ""
    @State private var staff: [StudioStaff] = []
    @State private var inviting = false
    @State private var saving = false
    @State private var savedNote = false
    @State private var error: String?
    @State private var note: String?
    @State private var removing: StudioStaff?

    private var me: String { (API.shared.email ?? "").lowercased() }
    private var isOwner: Bool { staff.isEmpty || staff.contains { $0.email.lowercased() == me && $0.isOwner } }
    private var plan: StudioPlan { draft.planInfo }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                if !studios.live { notLiveCard }
                brandCard
                previewCard
                linkCard
                pricesCard
                agreementCard
                teamCard
                planCard
                if let note { Label(note, systemImage: "checkmark.circle").font(Theme.sans(13)).foregroundStyle(Theme.moss) }
                if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
                Color.clear.frame(height: 70)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { saveBar }
        .sheet(isPresented: $inviting) {
            StaffInviteSheet(studio: draft, plan: plan, count: staff.count) { added in
                note = "\(added) can sign in now with their own email."
                Task { await loadStaff() }
            }
        }
        .confirmationDialog("Remove \(removing?.name ?? removing?.email ?? "")?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                guard let s = removing else { return }
                Task {
                    do {
                        try await API.shared.rpcVoid("developist_remove_staff", ["s": draft.id.uuidString.lowercased(), "e": s.email])
                        note = "\(s.name ?? s.email) was removed."
                        await loadStaff()
                    } catch { self.error = error.localizedDescription }
                }
            }
        } message: { Text("They lose access to this studio's requests and projects right away.") }
        .task { reset(); await loadStaff() }
        .onChange(of: studios.current.id) { reset(); Task { await loadStaff() } }
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(upright: "Your", italic: "studio", size: 34)
                Spacer()
                if studios.mine.count > 1 {
                    Menu {
                        ForEach(studios.mine) { s in
                            Button { studios.choose(s) } label: {
                                if s.id == studios.current.id { Label(s.name, systemImage: "checkmark") } else { Text(s.name) }
                            }
                        }
                    } label: { Pill(text: "Switch", symbol: "arrow.left.arrow.right") }
                }
            }
            Text("Your name, color, prices and agreement are what your clients see. Everything else works the same as it does for The Developist.")
                .font(Theme.sans(14)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var notLiveCard: some View {
        Label("Studios switch on with the next update. You can look around, but changes won't save yet.", systemImage: "clock")
            .font(Theme.sans(13)).foregroundStyle(Theme.graphite).card()
    }

    private var brandCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Eyebrow(text: "Name and look")
            Field(label: "Studio name", text: $draft.name, prompt: "Pine & Pixel")
            Field(label: "One line about you", text: optional(\.tagline), prompt: "Apps for neighborhood shops")
            Field(label: "Website", text: optional(\.website), prompt: "https://", keyboard: .URL)
            Field(label: "Reply-to email for client emails", text: optional(\.replyEmail), prompt: "hello@yourstudio.com", keyboard: .emailAddress)
            VStack(alignment: .leading, spacing: 8) {
                Text("Accent color").font(Theme.sans(13, weight: .medium)).foregroundStyle(Theme.graphite)
                HStack(spacing: 10) {
                    ForEach(StudioSetupView.swatches, id: \.self) { hex in
                        let on = draft.accent.uppercased() == hex
                        Circle().fill(Color(hexString: hex) ?? Theme.ink).frame(width: 30, height: 30)
                            .overlay(Circle().stroke(Theme.linen, lineWidth: on ? 3 : 0).padding(2))
                            .overlay(Circle().stroke(on ? Theme.ink : Theme.hairline, lineWidth: 1))
                            .onTapGesture { draft.accent = hex }
                            .accessibilityLabel("Color \(hex)")
                    }
                    ColorPicker("", selection: Binding(get: { draft.accentColor }, set: { draft.accent = $0.hexString }), supportsOpacity: false)
                        .labelsHidden()
                }
            }
            if plan == .starter {
                Text("On Starter, client screens also show \"Powered by The Developist.\"")
                    .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
            }
        }
        .card()
        .disabled(!isOwner)
    }

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: "What clients see")
            VStack(alignment: .leading, spacing: 6) {
                Text(draft.name.isEmpty ? "Your studio" : draft.name).font(Theme.serif(28))
                if let t = draft.tagline, !t.isEmpty { Text(t).font(Theme.sans(14)).foregroundStyle(Theme.graphite) }
                Button {} label: { Text("Request an app") }
                    .buttonStyle(PrimaryButtonStyle(color: draft.accentColor)).allowsHitTesting(false).padding(.top, 6)
                if plan == .starter {
                    Text("Powered by The Developist").font(Theme.sans(11)).foregroundStyle(Theme.graphite).frame(maxWidth: .infinity)
                }
            }
            .padding(16)
            .background(Theme.linen, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .card()
    }

    private var linkCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: "Your client link")
            Text(draft.inviteLink.absoluteString.replacingOccurrences(of: "https://", with: ""))
                .font(Theme.sans(15, weight: .medium)).textSelection(.enabled)
            Text("Send this to clients. They can also type your code, \(draft.slug), in the app under Account.")
                .font(Theme.sans(13)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
            ShareLink(item: draft.inviteLink, message: Text("Send me your app request here:")) {
                Label("Share link", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .card()
    }

    private var pricesCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Eyebrow(text: "Packages and prices")
            Toggle(isOn: $ownPrices.animation()) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Use my own packages").font(Theme.sans(15, weight: .medium))
                    Text(ownPrices ? "Clients see your packages in estimates and quotes." : "Clients see The Developist's Web, Shop and Custom packages.")
                        .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                }
            }
            .tint(Theme.moss)
            if ownPrices {
                ForEach($packages) { $p in packageEditor($p) }
                if packages.count < 5 {
                    Button { packages.append(StudioPackage(name: "Package \(packages.count + 1)", setup: 1000, monthly: 49, timeline: "2 to 3 weeks")) } label: {
                        Label("Add a package", systemImage: "plus")
                    }
                    .font(Theme.sans(14, weight: .semibold))
                }
            }
            Field(label: "Hourly rate for work outside a size ($)", text: $hourlyText, prompt: "95", keyboard: .numberPad)
            Text("Quotes use this for the \"about n hours\" check and anything that doesn't fit small, medium or large.")
                .font(Theme.sans(12)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
        }
        .card()
        .disabled(!isOwner)
    }

    private func packageEditor(_ p: Binding<StudioPackage>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                TextField("Name", text: p.name).font(Theme.sans(16, weight: .semibold))
                Spacer()
                Button(role: .destructive) { let id = p.wrappedValue.id; packages.removeAll { $0.id == id } } label: {
                    Image(systemName: "trash").font(.system(size: 14))
                }
                .foregroundStyle(Theme.clay)
                .accessibilityLabel("Remove \(p.wrappedValue.name)")
            }
            HStack(spacing: 10) {
                money("To build", p.setup)
                money("Each month", p.monthly)
            }
            Field(label: "Timeline", text: p.timeline, prompt: "3 to 4 weeks")
        }
        .padding(14)
        .background(Theme.linen, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func money(_ label: String, _ value: Binding<Int>) -> some View {
        Field(label: label + " ($)", text: Binding(get: { value.wrappedValue == 0 ? "" : String(value.wrappedValue) },
                                                  set: { value.wrappedValue = Int($0.filter(\.isNumber)) ?? 0 }),
              prompt: "0", keyboard: .numberPad)
    }

    private var agreementCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: "Your agreement")
            Field(label: "Clients sign this by typing their name", text: optional(\.agreement),
                  prompt: "Leave empty to use The Developist's standard agreement.", axis: .vertical)
            Text("Have a lawyer look over your own terms before you use them.")
                .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
        }
        .card()
        .disabled(!isOwner)
    }

    private var teamCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Eyebrow(text: "Your team")
                Spacer()
                Text("\(staff.count) of \(plan.seats) seats").font(Theme.sans(12, weight: .medium)).foregroundStyle(Theme.graphite)
            }
            if staff.isEmpty {
                Text("Just you so far.").font(Theme.sans(14)).foregroundStyle(Theme.graphite)
            }
            ForEach(staff) { s in
                HStack(spacing: 12) {
                    Text(String((s.name ?? s.email).prefix(1)).uppercased())
                        .font(Theme.sans(14, weight: .semibold)).frame(width: 34, height: 34)
                        .background(Theme.linen, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.name ?? s.email).font(Theme.sans(15, weight: .medium))
                        Text(s.isOwner ? "Owner" : "Developer").font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                    }
                    Spacer()
                    if isOwner && s.email.lowercased() != me {
                        Button { removing = s } label: { Image(systemName: "xmark.circle").foregroundStyle(Theme.graphite) }
                            .accessibilityLabel("Remove \(s.name ?? s.email)")
                    }
                }
            }
            if isOwner {
                Button { inviting = true } label: { Label("Add someone", systemImage: "person.badge.plus") }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(staff.count >= plan.seats)
                if staff.count >= plan.seats && plan != .house {
                    Text("Every seat is in use. A bigger plan adds more.").font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                }
            }
            Text("Developers see and work on every request and project. Owners also edit this page and the team.")
                .font(Theme.sans(12)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    private var planCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: "Plan and payments")
            if plan == .house {
                Text("The Developist runs the platform, so there's no plan or fee here.")
                    .font(Theme.sans(14)).foregroundStyle(Theme.graphite)
            } else {
                ForEach([StudioPlan.starter, .studio, .agency]) { p in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: p == plan ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(p == plan ? Theme.moss : Theme.hairline).font(.system(size: 18))
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(p.label).font(Theme.sans(15, weight: .semibold))
                                Spacer()
                                Text(p.monthly == 0 ? "Free" : "$\(p.monthly)/mo").font(Theme.sans(14, weight: .medium))
                            }
                            Text("\(p.seats) seat\(p.seats == 1 ? "" : "s") · \(p.projects) · \(p.feePercent) of client payments")
                                .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                            Text(p.branding).font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                        }
                    }
                    .padding(.vertical, 4)
                }
                Text("Plans are set up on thedevelopist.com, not in the app.")
                    .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
            }
            Divider().overlay(Theme.hairline)
            VStack(alignment: .leading, spacing: 4) {
                Text("Getting paid by clients").font(Theme.sans(15, weight: .semibold))
                Text("Soon: clients pay you by card or bank right in their project, and the money goes straight to your own Stripe account. Until then, send invoices the way you do now and mark them paid in Money.")
                    .font(Theme.sans(13)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
    }

    private var saveBar: some View {
        Group {
            if isOwner {
                Button {
                    Task { await save() }
                } label: {
                    if savedNote { Label("Saved", systemImage: "checkmark") } else { Text(saving ? "Saving..." : "Save changes") }
                }
                .buttonStyle(PrimaryButtonStyle(color: draft.accentColor))
                .disabled(saving || !studios.live || draft.name.trimmed.count < 2)
                .padding(.horizontal, 20).padding(.vertical, 10)
                .background(Theme.linen.opacity(0.96))
            }
        }
    }

    // MARK: Data

    static let swatches = ["#0B0B0B", "#2F5D50", "#1F3A5F", "#7A2E3A", "#B5651D", "#5B4B8A"]

    /// A text field binding for an optional string on the draft.
    private func optional(_ key: WritableKeyPath<Studio, String?>) -> Binding<String> {
        Binding(get: { draft[keyPath: key] ?? "" }, set: { draft[keyPath: key] = $0.isEmpty ? nil : $0 })
    }

    private func nul(_ v: String?) -> Any { v.flatMap { $0.isEmpty ? nil : $0 as Any } ?? NSNull() }

    private func reset() {
        draft = studios.current
        ownPrices = draft.packages?.isEmpty == false
        packages = draft.packages ?? Catalog.defaultPackages.map(StudioPackage.init)
        hourlyText = String(draft.hourly ?? 95)
    }

    private func loadStaff() async {
        guard studios.live else { staff = []; return }
        staff = (try? await API.shared.select("developist_studio_staff", ["studio_id": "eq.\(draft.id.uuidString.lowercased())", "order": "created_at"])) ?? []
    }

    private func save() async {
        saving = true; error = nil; note = nil; defer { saving = false }
        let clean = packages.filter { !$0.name.trimmed.isEmpty }
        var patch: [String: Any] = [
            "name": draft.name.trimmed,
            "tagline": nul(draft.tagline?.trimmed),
            "website": nul(draft.website?.trimmed),
            "reply_email": nul(draft.replyEmail?.trimmed.lowercased()),
            "accent": draft.accent,
            "hourly": Int(hourlyText.filter(\.isNumber)) ?? 95,
            "agreement": nul(draft.agreement?.trimmed),
        ]
        patch["packages"] = ownPrices && !clean.isEmpty
            ? clean.map { ["name": $0.name.trimmed, "setup": $0.setup, "monthly": $0.monthly, "from": $0.from ?? false,
                           "timeline": $0.timeline, "blurb": $0.blurb ?? "", "includes": $0.includes ?? []] as [String: Any] }
            : NSNull()
        do {
            try await API.shared.update("developist_studios", id: draft.id, patch)
            await studios.refreshCurrent()
            reset()
            withAnimation { savedNote = true }
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation { savedNote = false }
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Adds a developer or owner to a studio.
struct StaffInviteSheet: View {
    let studio: Studio
    let plan: StudioPlan
    let count: Int
    var done: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var name = ""
    @State private var role = "developer"
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SectionTitle(upright: "Add to", italic: studio.name, size: 30)
                    Field(label: "Their email", text: $email, prompt: "name@yourstudio.com", keyboard: .emailAddress)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    Field(label: "Name (optional)", text: $name)
                    Picker("Role", selection: $role) {
                        Text("Developer").tag("developer")
                        Text("Owner").tag("owner")
                    }
                    .pickerStyle(.segmented)
                    Text(role == "owner" ? "Owners can change prices, the agreement and the team." : "Developers work on requests and projects.")
                        .font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                    Text("\(count) of \(plan.seats) seats in use. They sign in with their own email, no shared passwords.")
                        .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                    if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
                    Button(busy ? "Adding..." : "Add") { Task { await add() } }
                        .buttonStyle(PrimaryButtonStyle(color: studio.accentColor))
                        .disabled(busy || !email.contains("@"))
                }
                .padding(20)
            }
            .linenScreen()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func add() async {
        busy = true; error = nil; defer { busy = false }
        do {
            try await API.shared.rpcVoid("developist_invite_staff", ["s": studio.id.uuidString.lowercased(), "e": email.trimmed.lowercased(),
                                                                       "n": name.trimmed, "r": role])
            done(name.trimmed.isEmpty ? email.trimmed : name.trimmed)
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

/// Start your own studio on The Developist (free Starter plan).
struct StartStudioView: View {
    var done: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var slug = ""
    @State private var slugEdited = false
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SectionTitle(upright: "Run your studio", italic: "here", size: 32)
                    Text("Take requests, send quotes, share progress and get sign-offs with your own name, prices and agreement. Your clients get the same app.")
                        .font(Theme.sans(14)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
                    Field(label: "Studio name", text: $name, prompt: "Pine & Pixel")
                        .onChange(of: name) { if !slugEdited { slug = Studios.slug(from: name) } }
                    Field(label: "Link name", text: Binding(get: { slug }, set: { slug = Studios.slug(from: $0); slugEdited = true }),
                          prompt: "pine-pixel")
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    if !slug.isEmpty {
                        Text("thedevelopist.com/s/\(slug)").font(Theme.sans(13, weight: .medium)).foregroundStyle(Theme.graphite)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Eyebrow(text: "Starts free")
                        Text("Starter: 1 seat, 1 active project, 2% of client payments once card payments open. Move up to Studio ($29/mo) or Agency ($79/mo) anytime for more seats, unlimited projects and a lower fee.")
                            .font(Theme.sans(13)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
                    }
                    .card()
                    if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
                    Button(busy ? "Setting up..." : "Start my studio") { Task { await create() } }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(busy || name.trimmed.count < 2 || slug.count < 3)
                }
                .padding(20)
            }
            .linenScreen()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }

    private func create() async {
        busy = true; error = nil; defer { busy = false }
        do {
            let id: UUID = try await API.shared.rpc("developist_create_studio", ["n": name.trimmed, "sl": slug])
            await Studios.shared.load()
            if let s = Studios.shared.mine.first(where: { $0.id == id }) { Studios.shared.choose(s) }
            done()
            dismiss()
        } catch {
            let text = error.localizedDescription
            self.error = text.localizedCaseInsensitiveContains("could not find") || text.localizedCaseInsensitiveContains("does not exist")
                ? "Studios aren't switched on yet. They open with the next update." : text
        }
    }
}

/// A client joins the studio that sent them (by link or code).
struct JoinStudioView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @State private var found: Studio?
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SectionTitle(upright: "Working with", italic: "a studio?", size: 32)
                    Text("Paste the link they sent you, or type their code. Your request goes straight to them, with their prices.")
                        .font(Theme.sans(14)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
                    Field(label: "Studio link or code", text: $code, prompt: "thedevelopist.com/s/...")
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .onSubmit { Task { await find() } }
                    Button(busy ? "Looking..." : "Find studio") { Task { await find() } }
                        .buttonStyle(SecondaryButtonStyle())
                        .disabled(busy || code.trimmed.count < 3)
                    if let found {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(found.name).font(Theme.serif(28))
                            if let t = found.tagline { Text(t).font(Theme.sans(14)).foregroundStyle(Theme.graphite) }
                            if let w = found.website, let url = URL(string: w) {
                                Link(w.replacingOccurrences(of: "https://", with: ""), destination: url).font(Theme.sans(13, weight: .medium))
                            }
                            Button("Work with \(found.name)") {
                                Studios.shared.join(found)
                                dismiss()
                            }
                            .buttonStyle(PrimaryButtonStyle(color: found.accentColor))
                            .padding(.top, 6)
                        }
                        .card()
                    }
                    if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
                }
                .padding(20)
            }
            .linenScreen()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .presentationDetents([.large])
    }

    private func find() async {
        busy = true; error = nil; found = nil; defer { busy = false }
        do { found = try await Studios.shared.lookUp(code) } catch {
            let text = error.localizedDescription
            self.error = text.localizedCaseInsensitiveContains("could not find") ? "Studio links open with the next update." : text
        }
    }
}
