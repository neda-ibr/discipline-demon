import DisciplineCore
import DisciplineStore
import SwiftUI

struct MenuBarLabel: View {
    @Environment(PlannerStore.self) private var store

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { _ in
            if let next = store.nextUp() {
                Text("\(next.start.formatted(date: .omitted, time: .shortened)) \(next.title)")
            } else {
                Text("All done 😈")
            }
        }
    }
}

struct MenuBarView: View {
    @Environment(PlannerStore.self) private var store
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let remaining = store.remainingToday()
        Text(remaining.isEmpty ? "Nothing left today" : "\(remaining.count) left today")
        Divider()
        ForEach(remaining.prefix(12)) { e in
            Text("\(e.start.formatted(date: .omitted, time: .shortened))  \(e.title)")
        }
        Divider()
        Button("Open Discipline Demon") {
            NSApp.activate()
            openWindow(id: "main")
        }
        Button("Email My Day") { emailDay(store, day: store.today) }
        Divider()
        Button("Quit Discipline Demon") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}

@MainActor
func emailDay(_ store: PlannerStore, day: DayKey) {
    EmailComposer.compose(subject: DaySummary.subject(day: day, calendar: store.calendar),
                          body: DaySummary.plainText(day: day, items: store.summaryItems(on: day), calendar: store.calendar))
}
