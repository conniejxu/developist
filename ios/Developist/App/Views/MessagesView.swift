import SwiftUI

struct MessagesView: View {
    let store: ProjectStore
    var startAsUpdate = false
    @State private var draft = ""
    @State private var asUpdate = false
    @State private var sending = false
    @State private var error: String?

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        if store.messages.isEmpty {
                            Text(store.studio ? "No messages yet." : "Questions, feedback, or something to share? Send it here and we'll reply, usually the same day.")
                                .font(Theme.sans(14)).foregroundStyle(Theme.graphite).padding(.top, 20)
                        }
                        ForEach(store.messages) { m in bubble(m).id(m.id) }
                    }
                    .padding(20)
                }
                .onAppear { if let last = store.messages.last { proxy.scrollTo(last.id, anchor: .bottom) } }
                .onChange(of: store.messages.count) { _, _ in
                    if let last = store.messages.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                }
            }
            composer
        }
        .linenScreen()
        .navigationTitle("Messages")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await store.load() }
        .onAppear { if startAsUpdate { asUpdate = true } }
    }

    /// Mine on the right, theirs on the left. Studio updates show as a card.
    @ViewBuilder
    private func bubble(_ m: ProjectMessage) -> some View {
        let mine = m.fromStudio == store.studio
        if m.isUpdate {
            VStack(alignment: .leading, spacing: 6) {
                Eyebrow(text: "Update · \(Fmt.day(m.createdAt))")
                Text(m.body).font(Theme.sans(15)).textSelection(.enabled)
            }
            .card()
        } else {
            HStack {
                if mine { Spacer(minLength: 48) }
                VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
                    Text(m.body).font(Theme.sans(15)).textSelection(.enabled)
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background(mine ? Theme.ink : Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .foregroundStyle(mine ? Theme.linen : Theme.ink)
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(mine ? .clear : Theme.hairline))
                    Text((m.fromStudio ? "The Developist" : (m.senderEmail ?? "Client")) + " · " + Fmt.ago(m.createdAt))
                        .font(Theme.sans(11)).foregroundStyle(Theme.graphite)
                }
                if !mine { Spacer(minLength: 48) }
            }
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let error { Text(error).font(Theme.sans(12)).foregroundStyle(Theme.clay) }
            if store.studio {
                Toggle("Post as a project update", isOn: $asUpdate).font(Theme.sans(13))
            }
            HStack(alignment: .bottom, spacing: 10) {
                TextField("Message", text: $draft, axis: .vertical)
                    .font(Theme.sans(15)).lineLimit(1...6)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.hairline))
                Button { Task { await send() } } label: {
                    Image(systemName: "arrow.up").font(.system(size: 16, weight: .semibold))
                        .frame(width: 40, height: 40).background(Theme.ink, in: Circle()).foregroundStyle(Theme.linen)
                }
                .disabled(draft.trimmed.isEmpty || sending)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(Theme.linen)
    }

    private func send() async {
        sending = true; error = nil; defer { sending = false }
        do { try await store.send(draft, update: asUpdate); draft = ""; asUpdate = false }
        catch { self.error = error.localizedDescription }
    }
}
