import DisciplineStore
import SwiftUI

/// The brain dump: type, press Return, drag onto the calendar later.
struct InboxView: View {
    @Environment(PlannerStore.self) private var store
    @State private var draft = ""

    var body: some View {
        Section {
            TextField("Dump a task and press Return", text: $draft)
                .textFieldStyle(.roundedBorder)
                .onSubmit {
                    store.addTask(draft)
                    draft = ""
                }
            ForEach(store.inboxTasks()) { task in
                VStack(alignment: .leading, spacing: 2) {
                    Text(task.title)
                    if task.carryOverCount > 0 {
                        Text("carried over (\(task.carryOverCount)×)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .draggable(DragItem.task(task.id).string)
                .contextMenu {
                    Button("Delete", role: .destructive) { store.delete(task) }
                }
            }
        } header: {
            Text("Inbox")
        }
        .dropDestination(for: String.self) { items, _ in
            guard case .task(let id)? = items.first.flatMap(DragItem.init), let t = store.task(id: id) else { return false }
            store.unschedule(t)
            return true
        }
    }
}
