import SwiftUI

/// Chat about a request before there's a project. The studio and the person who sent it both use this.
struct LeadChat: View {
    let request: AppRequest
    let studio: Bool
    var onSent: () async -> Void = {}
    @State private var messages: [LeadMessage] = []
    @State private var draft = ""
    @State private var sending = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: studio ? "Messages with \(request.name.split(separator: " ").first.map(String.init) ?? request.name)" : "Messages with the studio")
            if messages.isEmpty {
                Text(studio ? "Reply here. They get a notification if they have the app, and the request moves to Replied." : "Ask anything about your request. We reply within 1 business day. No call needed.")
                    .font(Theme.sans(13)).foregroundStyle(Theme.graphite)
            }
            ForEach(messages) { m in
                let mine = m.fromStudio == studio
                HStack {
                    if mine { Spacer(minLength: 40) }
                    VStack(alignment: mine ? .trailing : .leading, spacing: 3) {
                        Text(m.body).font(Theme.sans(15))
                            .padding(.horizontal, 12).padding(.vertical, 9)
                            .background(mine ? Theme.ink : Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .foregroundStyle(mine ? Theme.linen : Theme.ink)
                        Text(Fmt.ago(m.createdAt)).font(Theme.sans(10)).foregroundStyle(Theme.graphite)
                    }
                    if !mine { Spacer(minLength: 40) }
                }
            }
            HStack(alignment: .bottom, spacing: 8) {
                TextField("Write a message", text: $draft, axis: .vertical).lineLimit(1...5).font(Theme.sans(15))
                    .padding(10).background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
                Button { Task { await send() } } label: {
                    Image(systemName: "arrow.up").font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.linen)
                        .frame(width: 38, height: 38).background(Theme.ink, in: Circle())
                }
                .disabled(draft.trimmed.isEmpty || sending)
            }
            if let error { Text(error).font(Theme.sans(12)).foregroundStyle(Theme.clay) }
        }
        .card()
        .task { await load() }
    }

    private func load() async {
        messages = (try? await API.shared.select("developist_lead_messages", ["request_id": "eq.\(request.id.uuidString.lowercased())", "order": "created_at"])) ?? messages
    }

    private func send() async {
        sending = true; defer { sending = false }
        var row: [String: Any] = ["request_id": request.id.uuidString.lowercased(), "body": draft.trimmed, "sender_email": API.shared.email ?? ""]
        if studio { row["from_studio"] = true }
        do {
            let m: LeadMessage = try await API.shared.insert("developist_lead_messages", row)
            messages.append(m); draft = ""; error = nil
            await onSent()
            _ = try? await API.shared.function("developist-request", ["action": studio ? "tell" : "notify", "request_id": request.id.uuidString.lowercased(),
                                                                  "event": "lead_message", "detail": m.body], auth: true)
        } catch { self.error = error.localizedDescription }
    }
}

/// The client's view of a request they sent: where it stands, the quote, chat, and booking a call.
struct LeadRoomView: View {
    let request: AppRequest
    @State private var booking = false
    @State private var booked = false

    private var stepIndex: Int {
        switch request.status {
        case "new": 0
        case "replied", "call": 1
        case "quoted": 2
        case "won": 3
        default: 1
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Eyebrow(text: "Your request")
                    SectionTitle(upright: "", italic: request.title, size: 36)
                    if let at = request.createdAt { Text("Sent \(Fmt.day(at))").font(Theme.sans(13)).foregroundStyle(Theme.graphite) }
                }
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(["We got it", "Talking it through", "Your quote", "Project started"].enumerated()), id: \.offset) { i, label in
                        HStack(spacing: 10) {
                            Image(systemName: i < stepIndex ? "checkmark.circle.fill" : i == stepIndex ? "circle.inset.filled" : "circle")
                                .foregroundStyle(i <= stepIndex ? Theme.ink : Theme.sand)
                            Text(label).font(Theme.sans(15, weight: i == stepIndex ? .semibold : .regular))
                                .foregroundStyle(i <= stepIndex ? Theme.ink : Theme.graphite)
                        }
                    }
                }.card()
                if request.status == "quoted", let setup = request.quoteSetup {
                    VStack(alignment: .leading, spacing: 6) {
                        Eyebrow(text: "Your quote · \(request.package ?? "")")
                        Text("\(Fmt.money(setup)) setup").font(Theme.serif(30))
                        Text("+ \(Fmt.money(request.quoteMonthly)) a month after launch").font(Theme.sans(15, weight: .medium))
                        HStack(spacing: 2) { Text("What the monthly plan covers").font(Theme.sans(13)).foregroundStyle(Theme.graphite); InfoButton(topic: .membership) }
                        Text("Reply below to go ahead, and we'll send your proposal and agreement to sign here.")
                            .font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                    }.card()
                    MarketCompare(package: request.package, setup: setup, monthly: request.quoteMonthly ?? 0)
                }
                LeadChat(request: request, studio: false)
                VStack(alignment: .leading, spacing: 8) {
                    Button { booking = true } label: { Label(booked ? "Call booked" : "Book a call (optional)", systemImage: "calendar.badge.plus") }
                        .buttonStyle(SecondaryButtonStyle())
                    HStack(spacing: 2) {
                        Text("Rather not talk on the phone? Just write above. You never need a call to get a quote or build your app.")
                            .font(Theme.sans(12)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
                        InfoButton(topic: .talk)
                    }
                }
            }
            .padding(20)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $booking) {
            BookCallView(projectId: nil, requestId: request.id) {
                booked = true
                _ = try? await API.shared.function("developist-request", ["action": "notify", "request_id": request.id.uuidString.lowercased(), "event": "booked"], auth: true)
            }
        }
    }
}
