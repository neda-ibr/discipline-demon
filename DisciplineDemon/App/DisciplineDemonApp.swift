import DisciplineStore
import SwiftData
import SwiftUI

@main
struct DisciplineDemonApp: App {
    private let model = AppModel.shared

    var body: some Scene {
        WindowGroup {
            MainView()
                .environment(model.store)
        }
        .modelContainer(model.container)
    }
}
