import Foundation
import SwiftData

/// A read-only calendar added from its secret iCal address.
@Model
public final class CalendarSource {
    public var id: UUID = UUID()
    public var name: String = ""
    public var icsURL: String = ""
    public var colorHex: String = "#4A90E2"
    public var isEnabled: Bool = true
    public var lastFetchedAt: Date?
    public var lastError: String?
    /// The last calendar file that downloaded and parsed successfully.
    public var rawICS: String?

    public init(name: String, icsURL: String, colorHex: String) {
        self.name = name
        self.icsURL = icsURL
        self.colorHex = colorHex
    }
}
