import SwiftUI

/// The website's request form, native. Posts to the developist-request function like the site does.
struct RequestView: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var email = ""
    @State private var business = ""
    @State private var website = ""
    @State private var businessType = ""
    @State private var wants: Set<String> = []
    @State private var details = ""
    @State private var plan = ""
    @State private var budget = ""
    @State private var timeline = ""
    @State private var heard = ""
    @State private var talk = UserDefaults.standard.string(forKey: "developist.talk") ?? "either"
    @State private var sending = false
    @State private var error: String?
    @State private var sent = false

    private var ready: Bool {
        !name.trimmed.isEmpty && email.contains("@") && email.contains(".") && details.trimmed.count >= 10
    }

    var body: some View {
        NavigationStack {
            Group {
                if sent { done } else { form }
            }
            .linenScreen()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(sent ? "Done" : "Cancel") { dismiss() } } }
        }
        .onAppear {
            if email.isEmpty { email = state.email ?? "" }
            if plan.isEmpty, let p = state.requestDraftPlan { plan = p }
            if details.isEmpty, let n = state.requestDraftNote { details = n + "\n\n" }
            state.requestDraftPlan = nil; state.requestDraftNote = nil
        }
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SectionTitle(upright: "Tell us about", italic: "your business", size: 34)
                Text(Studios.shared.current.isHouse ? "We reply within two business days. No spam, ever."
                                                    : "This goes to \(Studios.shared.current.name). No spam, ever.")
                    .font(Theme.sans(14)).foregroundStyle(Theme.graphite)
                Field(label: "Your name", text: $name)
                Field(label: "Email", text: $email, keyboard: .emailAddress)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                Field(label: "Business name", text: $business)
                Field(label: "Website or Instagram", text: $website, keyboard: .URL)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                picker("Type of business", $businessType, Catalog.businessTypes)
                VStack(alignment: .leading, spacing: 8) {
                    Text("What do you want to build?").font(Theme.sans(13, weight: .medium)).foregroundStyle(Theme.graphite)
                    FlowLayout {
                        ForEach(Catalog.wants, id: \.self) { w in
                            Button { if wants.contains(w) { wants.remove(w) } else { wants.insert(w) } } label: {
                                Pill(text: w, selected: wants.contains(w))
                            }.buttonStyle(.plain)
                        }
                    }
                }
                Field(label: "Tell us about it", text: $details, prompt: "What should the app do? Who will use it?", axis: .vertical)
                picker("Package", $plan, ["Web App", "Shop App", "Custom App"], none: "Not sure yet")
                picker("Budget", $budget, Catalog.budgets)
                picker("When do you want to start?", $timeline, Catalog.timelines)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 2) { Text("How do you like to talk?").font(Theme.sans(13, weight: .medium)).foregroundStyle(Theme.graphite); InfoButton(topic: .talk) }
                    FlowLayout(spacing: 6) {
                        ForEach(TalkPref.allCases) { t in
                            Button { talk = t.rawValue } label: { Pill(text: t.label, selected: talk == t.rawValue) }.buttonStyle(.plain)
                        }
                    }
                    Text(TalkPref(rawValue: talk)?.detail ?? "").font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                }
                Field(label: "How did you hear about us? (optional)", text: $heard)
                if let error { Text(error).font(Theme.sans(14)).foregroundStyle(Theme.clay) }
                Button(sending ? "Sending..." : "Send request") { Task { await send() } }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!ready || sending)
                    .opacity(ready ? 1 : 0.5)
            }
            .padding(20)
        }
    }

    private var done: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark.circle").font(.system(size: 44, weight: .light))
            SectionTitle(upright: "Thanks, we got", italic: "your request.", size: 34).multilineTextAlignment(.center)
            Text("We'll reply \(talk == "messages" ? "in writing, " : "")within two business days at \(email). If we move ahead, your proposal, contract, and payments show up under My project.")
                .font(Theme.sans(15)).foregroundStyle(Theme.graphite).multilineTextAlignment(.center)
            Spacer()
        }
        .padding(28)
    }

    private func picker(_ label: String, _ value: Binding<String>, _ options: [String], none: String = "Choose one") -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(Theme.sans(13, weight: .medium)).foregroundStyle(Theme.graphite)
            Menu {
                Button(none) { value.wrappedValue = "" }
                ForEach(options, id: \.self) { o in Button(o) { value.wrappedValue = o } }
            } label: {
                HStack {
                    Text(value.wrappedValue.isEmpty ? none : value.wrappedValue).font(Theme.sans(16))
                        .foregroundStyle(value.wrappedValue.isEmpty ? Theme.graphite : Theme.ink)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 12)).foregroundStyle(Theme.graphite)
                }
                .padding(12)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
            }
        }
    }

    private func send() async {
        sending = true; error = nil
        defer { sending = false }
        do {
            try await API.shared.function("developist-request", [
                "name": name.trimmed, "email": email.trimmed.lowercased(), "business": business.trimmed,
                "website": website.trimmed, "business_type": businessType, "wants": Array(wants),
                "details": details.trimmed, "plan": plan, "budget": budget, "timeline": timeline,
                "heard": heard.trimmed.isEmpty ? "iPhone app" : heard.trimmed + " (iPhone app)", "talk": talk,
                "studio": Studios.shared.current.isHouse ? "" : Studios.shared.current.slug,
            ], auth: false)
            UserDefaults.standard.set(talk, forKey: "developist.talk")
            sent = true
        } catch {
            self.error = error.localizedDescription
        }
    }
}
