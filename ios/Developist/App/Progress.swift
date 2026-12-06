import SwiftUI

/// How far along a project is, worked out from its stage and checklist. No extra data needed.
struct ProjectProgress {
    let project: Project
    let tasks: [ProjectTask]
    let lastUpdate: Date?

    /// 0...1. Each stage on the path is an equal slice; checked-off tasks fill in the current slice.
    var fraction: Double {
        let stage = project.stageInfo
        if stage == .launched || stage == .closed { return 1 }
        let slices = Double(Stage.path.count - 1)
        let done = tasks.isEmpty ? 0 : Double(tasks.filter(\.isDone).count) / Double(tasks.count)
        let inStage = stage.step >= Stage.onboarding.step ? done : 0
        return min(1, (Double(stage.step) + inStage * 0.95) / slices)
    }
    var percent: Int { Int((fraction * 100).rounded()) }

    var waitingOnClient: [ProjectTask] { tasks.filter { $0.isClient && !$0.isDone } }
    var studioOpen: [ProjectTask] { tasks.filter { !$0.isClient && !$0.isDone } }
    var recentlyDone: [ProjectTask] { tasks.filter(\.isDone).sorted { ($0.doneAt ?? .distantPast) > ($1.doneAt ?? .distantPast) } }

    /// Building, testing or onboarding with no studio update in a week.
    var needsCheckIn: Bool {
        guard [.onboarding, .building, .testing].contains(project.stageInfo) else { return false }
        guard let lastUpdate else { return true }
        return Date().timeIntervalSince(lastUpdate) > 7 * 86_400
    }

    /// What the client is waiting for, in plain words.
    var headline: String {
        switch project.stageInfo {
        case .proposal: "Proposal ready to review"
        case .agreement: project.agreementSignedAt == nil ? "Agreement ready to sign" : "Agreement signed"
        case .deposit: project.depositPaidAt == nil ? "Deposit to start the build" : "Deposit paid, getting set up"
        case .onboarding: "Getting your brand files and accounts"
        case .building: "Your app is being built"
        case .testing: "Test version ready to try"
        case .launched: "Live and on your monthly plan"
        case .paused: "Paused"
        case .closed: "Project closed"
        }
    }
}

/// The big progress bar with milestone dots, used at the top of every project room.
struct ProgressCard: View {
    let progress: ProjectProgress
    let studio: Bool
    var onAskUpdate: (() -> Void)? = nil
    var onPostUpdate: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(progress.percent)%").font(Theme.serif(44))
                Text(progress.headline).font(Theme.sans(14, weight: .medium)).foregroundStyle(Theme.graphite)
                Spacer()
            }
            MilestoneBar(fraction: progress.fraction, stage: progress.project.stageInfo)

            VStack(alignment: .leading, spacing: 8) {
                if let next = progress.project.nextStep, !next.trimmed.isEmpty {
                    row("arrow.right.circle", "Next", next)
                }
                if !progress.waitingOnClient.isEmpty {
                    row("hand.raised", studio ? "Waiting on client" : "Waiting on you",
                        progress.waitingOnClient.prefix(2).map(\.title).joined(separator: " · ")
                        + (progress.waitingOnClient.count > 2 ? " and \(progress.waitingOnClient.count - 2) more" : ""),
                        alert: !studio)
                }
                if let done = progress.recentlyDone.first {
                    row("checkmark.circle", "Last done", done.title + (done.doneAt.map { " · " + Fmt.ago($0) } ?? ""))
                }
                row("clock", "Last update", progress.lastUpdate.map { Fmt.ago($0) } ?? "None yet", alert: studio && progress.needsCheckIn)
            }

            if studio {
                Button(progress.needsCheckIn ? "Post a check-in (it's been a while)" : "Post a progress update") { onPostUpdate?() }
                    .buttonStyle(PrimaryButtonStyle(color: progress.needsCheckIn ? Theme.clay : Theme.ink))
            } else {
                Button("Ask for an update") { onAskUpdate?() }.buttonStyle(SecondaryButtonStyle())
            }
        }
        .card()
    }

    private func row(_ symbol: String, _ label: String, _ value: String, alert: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol).font(.system(size: 14)).frame(width: 18).foregroundStyle(alert ? Theme.clay : Theme.graphite)
            Text(label).font(Theme.sans(13)).foregroundStyle(Theme.graphite).frame(width: 96, alignment: .leading)
            Text(value).font(Theme.sans(13, weight: .medium)).foregroundStyle(alert ? Theme.clay : Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A filled bar with a dot for each milestone and the current one labeled.
struct MilestoneBar: View {
    let fraction: Double
    let stage: Stage
    private let labels: [Stage] = [.proposal, .deposit, .building, .testing, .launched]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.sand).frame(height: 8)
                    Capsule().fill(stage.isActive || stage == .closed ? Theme.ink : Theme.graphite)
                        .frame(width: max(8, w * fraction), height: 8)
                    ForEach(Stage.path) { s in
                        let x = w * Double(s.step) / Double(Stage.path.count - 1)
                        Circle()
                            .fill(s.step <= stage.step ? Theme.ink : Theme.card)
                            .overlay(Circle().stroke(Theme.ink.opacity(s.step <= stage.step ? 0 : 0.35), lineWidth: 1.5))
                            .frame(width: 12, height: 12)
                            .position(x: min(max(6, x), w - 6), y: 6)
                    }
                }
                .frame(height: 12)
            }
            .frame(height: 12)
            HStack {
                ForEach(labels) { s in
                    Text(s.label).font(Theme.sans(10, weight: s == stage ? .semibold : .regular))
                        .foregroundStyle(s == stage ? Theme.ink : Theme.graphite)
                    if s != labels.last { Spacer(minLength: 0) }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress \(Int(fraction * 100)) percent, stage \(stage.label)")
    }
}
