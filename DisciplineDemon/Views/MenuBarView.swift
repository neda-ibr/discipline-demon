import DisciplineCore
import DisciplineStore
import Combine
import SwiftUI

struct MenuBarLabel: View {
    @Environment(PlannerStore.self) private var store
    @Environment(\.openWindow) private var openWindow
    /// Bumped once a minute so "next up" moves on. A TimelineView here makes SwiftUI redraw the
    /// menu bar label in an endless loop at launch, so the app never shows its window.
    @State private var minute = Date.now
    private let ticker = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    var body: some View {
        let _ = minute
        Group {
            if let next = store.nextUp() {
                Text("\(next.start.formatted(date: .omitted, time: .shortened)) \(next.title)")
            } else {
                Text("All done 😈")
            }
        }
        .onReceive(ticker) { minute = $0 }
        .onAppear {
            AppModel.shared.openMainWindow = { [openWindow] in
                NSApp.activate()
                openWindow(id: "main")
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
        Button("Request a Feature…") { FeedbackLinks.requestFeature() }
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
