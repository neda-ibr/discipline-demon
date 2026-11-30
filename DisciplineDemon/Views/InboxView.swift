import DisciplineStore
import SwiftUI

/// The brain dump: type, press Return, drag onto the calendar later.
struct InboxView: View {
    @Environment(PlannerStore.self) private var store
    @State private var draft = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        let tasks = store.inboxTasks()
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(text: "Inbox", count: tasks.count)
            addField
            if tasks.isEmpty {
                Text("Empty. Add whatever's on your mind, then drag it onto your day.")
                    .font(Theme.rounded(12))
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 2)
            }
            ForEach(tasks) { task in
                TaskCard(task: task)
            }
        }
    }

    private var addField: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isTyping ? Theme.accent : Theme.muted)
            TextField("Add a task…", text: $draft)
                .textFieldStyle(.plain)
                .font(Theme.rounded(13))
                .foregroundStyle(Theme.ink)
                .focused($isTyping)
                .onSubmit(add)
            if !draft.trimmingCharacters(in: .whitespaces).isEmpty {
                Button("Add", action: add)
                    .buttonStyle(.plain)
                    .font(Theme.rounded(12, .semibold))
                    .foregroundStyle(Theme.accent)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 36)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner))
        .overlay(RoundedRectangle(cornerRadius: Theme.corner).strokeBorder(isTyping ? Theme.accent.opacity(0.6) : Theme.line))
        .contentShape(Rectangle())
        .onTapGesture { isTyping = true }
    }

    private func add() {
        store.addTask(draft)
        draft = ""
        isTyping = true
    }
}

/// One inbox task: tick it off, or drag it onto the calendar.
private struct TaskCard: View {
    @Environment(PlannerStore.self) private var store
    let task: TaskItem
    @State private var hovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Button { store.toggleDone(task) } label: {
                Image(systemName: "circle")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.task.ink)
            }
            .buttonStyle(.plain)
            .help("Mark as done")
            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(Theme.rounded(13))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if task.carryOverCount > 0 {
                    Text(task.carryOverCount == 1 ? "from yesterday" : "carried over \(task.carryOverCount) times")
                        .font(Theme.rounded(11))
                        .foregroundStyle(Theme.muted)
                }
            }
            Spacer(minLength: 0)
            if hovering {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.muted)
                    .help("Drag onto the calendar")
            }
        }
        .padding(10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner))
        .overlay(RoundedRectangle(cornerRadius: Theme.corner).strokeBorder(Theme.line))
        .onHover { hovering = $0 }
        .draggable(DragItem.task(task.id))
        .contextMenu {
            Button("Delete", role: .destructive) { store.delete(task) }
        }
    }
}
