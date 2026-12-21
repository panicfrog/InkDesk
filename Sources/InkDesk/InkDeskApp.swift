import InkDeskCore
import SwiftUI

@main
struct InkDeskApp: App {
    init() {
        AppPaths.importPreferences()
    }

    var body: some Scene {
        Window("InkDesk", id: "desk") {
            WorkspaceView()
        }
        .defaultSize(width: 1090, height: 740)
    }
}
