import DisciplineCore
import DisciplineStore
import SwiftUI

/// Flexible and weekly routines waiting to be dragged onto a time.
struct TrayView: View {
    @Environment(PlannerStore.self) private var store
    let day: DayKey
    let onManageRoutines: () -> Void

    var body: some View {
        let tray = store.trayOccurrences(day: day)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SectionTitle(text: day == store.today ? "To place today" : "To place", count: tray.count)
                if !store.routines().isEmpty {
                    Button("Routines", action: onManageRoutines)
                        .buttonStyle(.plain)
                        .font(Theme.rounded(12, .medium))
                        .foregroundStyle(Theme.accent)
                }
            }
            if store.routines().isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No routines yet. Add the things you do every day or every week, like breakfast or laundry.")
                        .font(Theme.rounded(12))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Add a routine", action: onManageRoutines)
                        .buttonStyle(SoftButtonStyle())
                }
            } else if tray.isEmpty {
                Text("All placed.")
                    .font(Theme.rounded(12))
                    .foregroundStyle(Theme.muted)
            }
            ForEach(tray) { o in
                let tint = Theme.tint(for: o.routine?.kind)
                HStack(spacing: 8) {
                    Circle().fill(tint.ink).frame(width: 7, height: 7)
                    Text(o.routine?.title ?? "")
                        .font(Theme.rounded(13))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text(o.routine?.kind == .weekly ? "this week" : "today")
                        .font(Theme.rounded(11))
                        .foregroundStyle(tint.ink)
                }
                .padding(.horizontal, 10)
                .frame(height: 34)
                .background(tint.fill, in: RoundedRectangle(cornerRadius: Theme.corner))
                .draggable(DragItem.occurrence(o.id))
                .contextMenu {
                    Button("Skip") { store.skip(o) }
                }
            }
        }
    }
}
