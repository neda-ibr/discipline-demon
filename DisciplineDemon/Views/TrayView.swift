import DisciplineCore
import DisciplineStore
import SwiftUI

/// Flexible and weekly routines waiting to be dragged onto a time.
struct TrayView: View {
    @Environment(PlannerStore.self) private var store
    let day: DayKey

    var body: some View {
        Section {
            let tray = store.trayOccurrences(day: day)
            if tray.isEmpty {
                Text("All placed").foregroundStyle(.secondary)
            }
            ForEach(tray) { o in
                HStack {
                    Text(o.routine?.title ?? "")
                    Spacer()
                    Text(o.routine?.kind == .weekly ? "weekly" : "daily")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .draggable(DragItem.occurrence(o.id))
                .contextMenu {
                    Button("Skip") { store.skip(o) }
                }
            }
        } header: {
            Text(day == store.today ? "To place today" : "To place")
        }
    }
}
