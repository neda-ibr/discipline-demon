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
                Color.clear.frame(width: 60, height: 1)
                ForEach(days, id: \.self) { day in
                    let date = day.startDate(in: store.calendar)
                    let isToday = day == store.today
                    VStack(spacing: 3) {
                        Text(date.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                            .font(Theme.rounded(10, .semibold))
                            .kerning(0.6)
                            .foregroundStyle(isToday ? Theme.accent : Theme.muted)
                        Text(date.formatted(.dateTime.day()))
                            .font(Theme.rounded(15, .semibold))
                            .foregroundStyle(isToday ? Color.white : Theme.ink)
                            .frame(width: 28, height: 28)
                            .background(isToday ? Theme.accent : Color.clear, in: Circle())
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 6)
            .padding(.trailing, 16)
            TimeGrid(days: days, onDrop: onDrop)
        }
    }
}
