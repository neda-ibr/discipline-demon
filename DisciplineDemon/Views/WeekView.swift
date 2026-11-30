import DisciplineCore
import DisciplineStore
import SwiftUI

/// Monday–Sunday side by side, with day names over each column.
struct WeekView: View {
    @Environment(PlannerStore.self) private var store
    let days: [DayKey]
    let onDrop: (DragItem, DayKey, Int) -> Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Color.clear.frame(width: 56)
                ForEach(days, id: \.self) { day in
                    let date = day.startDate(in: store.calendar)
                    VStack(spacing: 0) {
                        Text(date.formatted(.dateTime.weekday(.abbreviated)))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(date.formatted(.dateTime.day()))
                            .font(.headline)
                            .foregroundStyle(day == store.today ? Color.accentColor : .primary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 4)
            Divider()
            TimeGrid(days: days, onDrop: onDrop)
        }
    }
}
