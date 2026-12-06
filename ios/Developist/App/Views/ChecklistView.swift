import SwiftUI

struct ChecklistView: View {
    let store: ProjectStore
    @State private var newTitle = ""
    @State private var newOwner = "client"
    @State private var newDetail = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SectionTitle(upright: "Onboarding", italic: "checklist", size: 36)
                group("For you", tasks: store.tasks.filter(\.isClient), canToggle: true)
                group(store.studio ? "For the studio" : "For us", tasks: store.tasks.filter { !$0.isClient }, canToggle: store.studio)
                if store.studio { addTask }
            }
            .padding(20)
        }
        .linenScreen()
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func group(_ title: String, tasks: [ProjectTask], canToggle: Bool) -> some View {
        if !tasks.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Eyebrow(text: store.studio && title == "For you" ? "For the client" : title)
                ForEach(tasks) { task in
                    Button { Task { await store.toggle(task) } } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 20)).foregroundStyle(task.isDone ? Theme.moss : Theme.graphite)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(task.title).font(Theme.sans(15, weight: .medium)).strikethrough(task.isDone, color: Theme.graphite)
                                    .multilineTextAlignment(.leading)
                                if let d = task.detail, !d.isEmpty {
                                    Text(d).font(Theme.sans(13)).foregroundStyle(Theme.graphite).multilineTextAlignment(.leading)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(Theme.ink)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!canToggle)
                }
            }
            .card()
        }
    }

    private var addTask: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: "Add a task")
            Field(label: "Task", text: $newTitle)
            Field(label: "Details (optional)", text: $newDetail)
            Picker("For", selection: $newOwner) {
                Text("Client").tag("client"); Text("Studio").tag("studio")
            }.pickerStyle(.segmented)
            Button("Add") {
                let t = newTitle.trimmed
                Task { try? await store.addTask(t, owner: newOwner, detail: newDetail); newTitle = ""; newDetail = "" }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(newTitle.trimmed.isEmpty)
        }
        .card()
    }
}
