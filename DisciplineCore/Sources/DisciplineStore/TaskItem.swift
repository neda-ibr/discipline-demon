import Foundation
import SwiftData

/// A one-off task. In the inbox while `scheduledStart` is nil.
@Model
public final class TaskItem {
    public var id: UUID = UUID()
    public var title: String = ""
    public var notes: String = ""
    public var createdAt: Date = Date()
    public var scheduledStart: Date?
    public var durationMinutes: Int = 30
    public var isDone: Bool = false
    public var doneAt: Date?
    public var carryOverCount: Int = 0

    public init(title: String, createdAt: Date) {
        self.title = title
        self.createdAt = createdAt
    }
}
