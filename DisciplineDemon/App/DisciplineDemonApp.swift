import DisciplineStore
import SwiftData
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Closing the window keeps the app in the menu bar.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

@main
struct DisciplineDemonApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let model = AppModel.shared

    var body: some Scene {
        Window("Discipline Demon", id: "main") {
            MainView()
                .environment(model.store)
                .environment(model.sync)
        }
        .modelContainer(model.container)

        MenuBarExtra {
            MenuBarView()
                .environment(model.store)
        } label: {
            MenuBarLabel()
                .environment(model.store)
        }

        Settings {
            SettingsView()
                .environment(model.store)
                .environment(model.sync)
        }
    }
}
