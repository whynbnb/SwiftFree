import SwiftUI

@main
struct SwiftFreeApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .windowResizability(.contentSize)
        .commands {
            AppCommands()
        }

        Window("About SwiftFree", id: "about") {
            AboutView()
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 420, height: 420)
    }
}

struct AppCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About SwiftFree") {
                openWindow(id: "about")
            }
        }
    }
}
