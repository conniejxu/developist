import SwiftUI

/// The client's team on a project, and how they like to talk. Owners invite and remove people.
struct TeamView: View {
    let store: ProjectStore
    @State private var inviting = false
    @State private var error: String?
    @State private var note: String?
    @State private var removing: Member?

    private var p: Project { store.project }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline) {
                    SectionTitle(upright: store.studio ? "Their" : "Your", italic: "team", size: 34)
                    InfoButton(topic: .team)
                }
                Text(store.studio ? "Everyone here sees the project and gets updates. Only owners can approve prices and designs."
                                  : "Add the people who help run \(p.business). Everyone sees the project and gets updates. Owners also approve and sign.")
                    .font(Theme.sans(14)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)

                VStack(spacing: 0) {
                    row(name: p.clientName, email: p.clientEmail, role: "owner", main: true, member: nil)
                    ForEach(store.members) { m in
                        Rectangle().fill(Theme.hairline).frame(height: 1)
                        row(name: m.name ?? "", email: m.email, role: m.role, main: false, member: m)
                    }
                }
                .card()

                if store.canApprove && !store.studio {
                    Button { inviting = true } label: { Label("Invite someone", systemImage: "person.badge.plus") }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(store.members.count >= 10)
                    Text("They sign in with their own email. No shared passwords. Up to 10 people.")
                        .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
                } else if !store.studio {
                    OwnerOnlyNote(store: store, what: "invite people")
                }

                talkCard

                if let note { Label(note, systemImage: "checkmark.circle").font(Theme.sans(13)).foregroundStyle(Theme.moss) }
                if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $inviting) { InviteSheet(store: store) { note = $0 } }
        .confirmationDialog("Remove \(removing?.display ?? "")?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                guard let m = removing else { return }
                Task {
                    do { try await store.remove(m); note = "\(m.display) was removed." } catch { self.error = error.localizedDescription }
                }
            }
        } message: { Text("They lose access to this project right away. You can invite them again later.") }
    }

    private func row(name: String, email: String, role: String, main: Bool, member: Member?) -> some View {
        let mine = email.lowercased() == (API.shared.email ?? "")
        return HStack(spacing: 12) {
            Text(initials(name.isEmpty ? email : name)).font(Theme.sans(13, weight: .semibold))
                .frame(width: 36, height: 36).background(role == "owner" ? Theme.ink : Theme.sand, in: Circle())
                .foregroundStyle(role == "owner" ? Theme.linen : Theme.ink)
            VStack(alignment: .leading, spacing: 2) {
                Text((name.isEmpty ? email : name) + (mine ? " (you)" : "")).font(Theme.sans(15, weight: .medium)).lineLimit(1)
                Text(name.isEmpty ? (main ? "Main contact" : "Invited") : email).font(Theme.sans(12)).foregroundStyle(Theme.graphite).lineLimit(1)
            }
            Spacer(minLength: 6)
            Text(role == "owner" ? "Owner" : "Staff").font(Theme.sans(12, weight: .medium)).foregroundStyle(Theme.graphite)
            if let member, !store.studio, store.canApprove || mine {
                Menu {
                    Button(mine ? "Leave this project" : "Remove", role: .destructive) { removing = member }
                } label: {
                    Image(systemName: "ellipsis").frame(width: 30, height: 30).foregroundStyle(Theme.ink)
                }
            }
        }
        .padding(.vertical, 10)
    }

    private func initials(_ s: String) -> String {
        let words = s.split(separator: " ").prefix(2)
        return words.count > 1 ? words.compactMap(\.first).map(String.init).joined().uppercased() : String(s.prefix(1)).uppercased()
    }

    private var talkCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 2) { Eyebrow(text: "How we talk"); Spacer(); InfoButton(topic: .talk) }
            ForEach(TalkPref.allCases) { t in
                Button {
                    guard !store.studio else { return }
                    Task {
                        do { try await store.setTalk(t); note = "Saved. \(t == .messages ? "We'll keep everything in writing." : "Thanks, noted.")" }
                        catch { self.error = error.localizedDescription }
                    }
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: store.talk == t ? "largecircle.fill.circle" : "circle")
                            .font(.system(size: 18)).foregroundStyle(store.talk == t ? Theme.ink : Theme.sand)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t.label).font(Theme.sans(15, weight: store.talk == t ? .semibold : .regular))
                            Text(t.detail).font(Theme.sans(12)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(store.studio)
            }
            if store.studio {
                Text(store.talk == .messages ? "They prefer messages. Keep it in writing and don't suggest calls." : "Only the client can change this.")
                    .font(Theme.sans(12)).foregroundStyle(Theme.graphite)
            }
        }
        .card()
    }
}

struct InviteSheet: View {
    let store: ProjectStore
    var done: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var email = ""
    @State private var role = "staff"
    @State private var busy = false
    @State private var error: String?

    private var ready: Bool { email.contains("@") && email.contains(".") }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SectionTitle(upright: "Invite to", italic: store.project.business, size: 32)
                    Field(label: "Name", text: $name, prompt: "Jess Rivera")
                    Field(label: "Email", text: $email, prompt: "jess@yourbusiness.com", keyboard: .emailAddress)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    VStack(alignment: .leading, spacing: 8) {
                        Text("What can they do?").font(Theme.sans(13, weight: .medium)).foregroundStyle(Theme.graphite)
                        roleChoice("staff", "Staff", "Sees everything, sends messages and files, asks for changes, books calls.")
                        roleChoice("owner", "Owner", "Everything staff can do, plus approve designs and prices, sign, pay, and change the plan.")
                    }
                    if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
                    Button(busy ? "Adding..." : "Add to the team") { Task { await send() } }
                        .buttonStyle(PrimaryButtonStyle()).disabled(!ready || busy).opacity(ready ? 1 : 0.5)
                    Text("Tell them to download The Developist and sign in with this email. The project will be waiting.")
                        .font(Theme.sans(12)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
            }
            .linenScreen()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.large])
    }

    private func roleChoice(_ id: String, _ title: String, _ detail: String) -> some View {
        Button { role = id } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: role == id ? "largecircle.fill.circle" : "circle").font(.system(size: 18))
                    .foregroundStyle(role == id ? Theme.ink : Theme.sand)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Theme.sans(15, weight: .semibold))
                    Text(detail).font(Theme.sans(12)).foregroundStyle(Theme.graphite).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(role == id ? Theme.ink : Theme.hairline, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func send() async {
        busy = true; error = nil; defer { busy = false }
        do {
            try await store.invite(email: email.trimmed.lowercased(), name: name.trimmed, role: role)
            done("\(name.trimmed.isEmpty ? email.trimmed : name.trimmed) was added as \(role == "owner" ? "an owner" : "staff").")
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

/// Shown to staff where an owner has to act.
struct OwnerOnlyNote: View {
    let store: ProjectStore
    let what: String
    @State private var asked = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Only an owner can \(what)", systemImage: "lock").font(Theme.sans(14, weight: .semibold))
            Text("Owners on this project: \(store.owners.joined(separator: ", ")).").font(Theme.sans(13)).foregroundStyle(Theme.graphite)
            Button(asked ? "Sent" : "Ask an owner") {
                Task { try? await store.send("Could an owner take a look? It's waiting for someone to \(what)."); asked = true }
            }
            .buttonStyle(SecondaryButtonStyle()).disabled(asked)
        }
        .card()
    }
}
