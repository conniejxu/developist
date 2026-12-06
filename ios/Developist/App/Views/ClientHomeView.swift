import SwiftUI

/// "My project": sign in, then the client's project room (or a list if they have more than one).
struct ClientHomeView: View {
    @Environment(AppState.self) private var state
    @State private var projects: [Project] = []
    @State private var loaded = false
    @State private var error: String?
    @State private var showRequest = false
    @State private var myRequests: [AppRequest] = []

    var body: some View {
        NavigationStack {
            Group {
                if !state.signedIn {
                    ScrollView { SignInView().padding(20).padding(.top, 20) }
                } else if !loaded {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if projects.count == 1 && myRequests.filter(\.isOpen).isEmpty {
                    ProjectRoomView(project: projects[0], studio: false)
                } else if projects.isEmpty {
                    empty
                } else {
                    list
                }
            }
            .linenScreen()
            .navigationDestination(for: Project.self) { ProjectRoomView(project: $0, studio: false) }
            .navigationDestination(for: AppRequest.self) { LeadRoomView(request: $0) }
            .sheet(isPresented: $showRequest) { RequestView() }
        }
        .task(id: state.signedIn) { await load() }
    }

    private var empty: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(upright: "No project", italic: "yet", size: 38).padding(.top, 24)
                requestCards
                Text("When we send you a proposal for \(state.email ?? "this email"), it shows up here with your contract, payments, files, and messages.")
                    .font(Theme.sans(15)).foregroundStyle(Theme.graphite)
                Button("Start a request") { showRequest = true }.buttonStyle(PrimaryButtonStyle())
                if let error { Text(error).font(Theme.sans(13)).foregroundStyle(Theme.clay) }
            }
            .padding(20)
        }
        .refreshable { await load() }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(upright: "Your", italic: "projects", size: 38).padding(.top, 12)
                requestCards
                ForEach(projects) { p in
                    NavigationLink(value: p) { ProjectRow(project: p) }.buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .refreshable { await load() }
    }

    @ViewBuilder private var requestCards: some View {
        ForEach(myRequests.filter(\.isOpen)) { r in
            NavigationLink(value: r) {
                VStack(alignment: .leading, spacing: 6) {
                    Eyebrow(text: "Your request")
                    Text(r.title).font(Theme.serif(24))
                    Text(r.status == "quoted" ? "Your quote is ready" : r.status == "new" ? "We got it. We reply within 2 business days." : "We're talking it through")
                        .font(Theme.sans(13)).foregroundStyle(r.status == "quoted" ? Theme.clay : Theme.graphite)
                }
                .foregroundStyle(Theme.ink).card()
            }.buttonStyle(.plain)
        }
    }

    private func load() async {
        guard state.signedIn else { loaded = false; return }
        let me = state.email ?? ""
        let reqs: [AppRequest] = (try? await API.shared.select("developist_requests", ["email": "eq.\(me)", "order": "created_at.desc"])) ?? []
        myRequests = reqs.filter { $0.email.lowercased() == me }
        do {
            // Row Level Security only returns projects for this email (and every project for admins,
            // so filter by email to show an admin their own client view).
            let all: [Project] = try await API.shared.select("developist_projects", ["order": "created_at.desc"])
            // Teammates (teams.sql) see the projects they were invited to. Until that's live this stays empty.
            let mine: [Member] = (try? await API.shared.select("developist_members", ["email": "eq.\(me)"])) ?? []
            let teamIDs = Set(mine.map(\.projectId))
            projects = all.filter { $0.clientEmail.lowercased() == me || teamIDs.contains($0.id) }
            error = nil
            // A client of another studio sees that studio's name, color and prices.
            if !state.showStudio {
                await Studios.shared.useClientStudio(projects.first?.studioId ?? myRequests.first?.studioId)
            }
        } catch {
            self.error = error.localizedDescription
        }
        loaded = true
    }
}

struct ProjectRow: View {
    let project: Project
    var progress: ProjectProgress? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(project.business).font(Theme.serif(24))
                Spacer()
                Pill(text: project.stageInfo.label)
            }
            Text("\(project.package ?? "App") · \(Fmt.money(project.quoteSetup)) + \(Fmt.money(project.quoteMonthly))/mo")
                .font(Theme.sans(13)).foregroundStyle(Theme.graphite)
            if let progress {
                HStack(spacing: 10) {
                    ProgressView(value: progress.fraction).tint(Theme.ink)
                    Text("\(progress.percent)%").font(Theme.sans(13, weight: .semibold))
                }
                HStack(spacing: 6) {
                    if progress.needsCheckIn { Pill(text: "Needs a check-in", symbol: "clock.badge.exclamationmark") }
                    if !progress.waitingOnClient.isEmpty { Pill(text: "\(progress.waitingOnClient.count) waiting on client", symbol: "hand.raised") }
                }
            } else {
                StageBar(stage: project.stageInfo)
            }
        }
        .foregroundStyle(Theme.ink)
        .card()
    }
}

struct StageBar: View {
    let stage: Stage
    var body: some View {
        HStack(spacing: 4) {
            ForEach(Stage.path) { s in
                Capsule().fill(s.step <= stage.step && stage.isActive ? Theme.ink : Theme.sand).frame(height: 5)
            }
        }
    }
}
