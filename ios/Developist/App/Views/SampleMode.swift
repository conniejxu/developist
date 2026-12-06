import SwiftUI

#if DEBUG
/// A slim strip while sample mode is on: which side you're seeing, a switch, and a way out.
struct SampleBar: View {
    @Environment(AppState.self) private var state

    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(Theme.clay).frame(width: 6, height: 6)
            Text("Sample data").font(Theme.sans(12, weight: .semibold))
            Text(Demo.role == "studio" ? "Studio view" : "Client view").font(Theme.sans(12)).foregroundStyle(Theme.graphite)
            Spacer()
            Button(Demo.role == "studio" ? "See client side" : "See studio side") {
                state.setSample(Demo.role == "studio" ? "client" : "studio")
            }
            .font(Theme.sans(12, weight: .semibold))
            Button("Exit") { state.setSample(nil) }
                .font(Theme.sans(12, weight: .medium)).foregroundStyle(Theme.graphite)
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 16)
        .frame(height: 32)
        .background(Theme.card)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1) }
        .sensoryFeedback(.impact(weight: .light), trigger: state.sampleEpoch)
    }
}

/// Account: turn sample mode on as either side.
struct SampleModeCard: View {
    @Environment(AppState.self) private var state

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Sample mode").font(Theme.sans(15, weight: .semibold))
                Spacer()
                Text("Test builds only").font(Theme.sans(11, weight: .medium)).foregroundStyle(Theme.graphite)
            }
            Text("Try the whole app with sample clients, payments, and calls. Nothing you do here reaches real projects.")
                .font(Theme.sans(13)).foregroundStyle(Theme.graphite)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button("Client side") { state.setSample("client") }.buttonStyle(SecondaryButtonStyle())
                Button("Studio side") { state.setSample("studio") }.buttonStyle(SecondaryButtonStyle())
            }
            if state.inSample {
                Button("Leave sample mode") { state.setSample(nil) }
                    .font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.clay)
                    .frame(maxWidth: .infinity)
            }
            Button("Show the welcome questions again") {
                UserDefaults.standard.set(false, forKey: "developist.welcomed")
                state.showWelcome = true
            }
            .font(Theme.sans(13, weight: .medium)).foregroundStyle(Theme.graphite)
            .frame(maxWidth: .infinity)
        }
        .card()
    }
}
#endif
