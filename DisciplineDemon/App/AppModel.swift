import AppKit
import Foundation
import DisciplineStore
import SwiftData

/// Owns the database and the store for the running app.
@MainActor
final class AppModel {
    static let shared = AppModel()

    let container: ModelContainer
    let store: PlannerStore
    let sync: CalendarSync
    private var observers: [NSObjectProtocol] = []
    /// Set by the menu bar label, which SwiftUI creates at launch and keeps alive.
    var openMainWindow: (() -> Void)?

    private init() {
        let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        let config: ModelConfiguration
        if isTesting {
            config = ModelConfiguration(isStoredInMemoryOnly: true)
        } else {
            // DISCIPLINE_DEMON_DATA_DIR lets developers try the app without touching their real plans.
            let dir = ProcessInfo.processInfo.environment["DISCIPLINE_DEMON_DATA_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
                ?? URL.applicationSupportDirectory.appending(path: "Discipline Demon", directoryHint: .isDirectory)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            config = ModelConfiguration(url: dir.appending(path: "planner.store"))
        }
        do {
            container = try ModelContainer(for: PlannerStore.schema, configurations: config)
        } catch {
            fatalError("Could not open the Discipline Demon database: \(error)")
        }
        container.mainContext.autosaveEnabled = true
        store = PlannerStore(context: container.mainContext)
        sync = CalendarSync(context: container.mainContext)
        store.eventProvider = { [sync] day in sync.instances(on: day) }
        if !isTesting { start() }
    }

    private func start() {
        store.removeUntouchedStarters()
        store.rolloverIfNeeded()
        sync.start()
        LoginItem.applyDefaultOnce()
        let rollover: @Sendable (Notification) -> Void = { _ in
            Task { @MainActor in AppModel.shared.store.rolloverIfNeeded() }
        }
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main, using: rollover))
        observers.append(NotificationCenter.default.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main, using: rollover))
    }
}
