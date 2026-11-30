import DisciplineStore
import SwiftData
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Closing the window keeps the app in the menu bar.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// Clicking the Dock or Launchpad icon while the app runs with no window open brings the window back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { AppModel.shared.openMainWindow?() }
        return true
    }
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
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1080, height: 720)
        // Always open the window at launch, even if it was closed when the app last quit.
        .defaultLaunchBehavior(.presented)
        .restorationBehavior(.disabled)
        .commands {
            CommandGroup(replacing: .help) {
                Button("Request a Feature…") { FeedbackLinks.requestFeature() }
                Button("Discipline Demon on GitHub") { NSWorkspace.shared.open(FeedbackLinks.repo) }
            }
        }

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
