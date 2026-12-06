import SwiftUI

/// Email code sign-in, shared with the other Connie Apps. Clients sign in with the email on their proposal.
struct SignInView: View {
    @Environment(AppState.self) private var state
    var title = "Your project, in one place."
    @State private var email = ""
    @State private var code = ""
    @State private var sent = false
    @State private var busy = false
    @State private var error: String?
    @State private var password = ""
    @State private var usePassword = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Eyebrow(text: "Sign in")
            Text(title).font(Theme.serif(34, italic: true))
            Text("Use the email on your proposal. We'll send you a 6-digit code.")
                .font(Theme.sans(15)).foregroundStyle(Theme.graphite)
            Field(label: "Email", text: $email, keyboard: .emailAddress)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .disabled(sent)
            if usePassword {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Password").font(Theme.sans(13, weight: .medium)).foregroundStyle(Theme.graphite)
                    SecureField("", text: $password).font(Theme.sans(16)).padding(12)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.hairline))
                }
            } else if sent {
                Field(label: "Code from your email", text: $code, keyboard: .numberPad)
                    .textContentType(.oneTimeCode)
            }
            if let error { Text(error).font(Theme.sans(14)).foregroundStyle(Theme.clay) }
            Button(busy ? "One moment..." : (usePassword ? "Sign in" : (sent ? "Sign in" : "Email me a code"))) { Task { await go() } }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(busy || !email.contains("@"))
            if sent {
                Button("Use a different email") { sent = false; code = "" }
                    .font(Theme.sans(14, weight: .medium)).frame(maxWidth: .infinity)
            }
            Button(usePassword ? "Use an email code instead" : "Sign in with a password") { usePassword.toggle(); error = nil }
                .font(Theme.sans(12)).foregroundStyle(Theme.graphite).frame(maxWidth: .infinity)
        }
        .card()
    }

    private func go() async {
        busy = true; error = nil
        defer { busy = false }
        let mail = email.trimmed.lowercased()
        do {
            if usePassword {
                try await API.shared.signIn(email: mail, password: password)
                await state.didSignIn()
            } else if !sent {
                try await API.shared.sendCode(to: mail)
                sent = true
            } else {
                try await API.shared.verifyCode(email: mail, code: code.trimmed)
                await state.didSignIn()
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
}
