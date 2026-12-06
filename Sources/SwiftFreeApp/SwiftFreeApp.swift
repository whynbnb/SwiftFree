import SwiftUI
import AppKit

/// Owns the shared monitor and the menu bar status item for the whole lifetime
/// of the app, so the window and the status item show the same snapshot.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let monitor = MemoryViewModel()

    fileprivate var openWindowAction: OpenWindowAction?
    private var statusBar: StatusBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor.startMonitoring()

        let controller = StatusBarController(monitor: monitor)
        controller.onOpenMain = { [weak self] in self?.openMainWindow() }
        controller.onOpenAbout = { [weak self] in self?.openAbout() }
        statusBar = controller

        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            NSApp.windows.first { $0.canBecomeMain && !($0 is NSPanel) }?.makeKeyAndOrderFront(nil)
        }
    }

    func openMainWindow() {
        if let openWindowAction {
            openWindowAction(id: "main")
        } else if let window = NSApp.windows.first(where: { $0.canBecomeMain && !($0 is NSPanel) }) {
            window.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func openAbout() {
        openWindowAction?(id: "about")
        NSApp.activate(ignoringOtherApps: true)
    }
}

@main
struct SwiftFreeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup("SwiftFree", id: "main") {
            ZStack {
                ContentView(vm: appDelegate.monitor)
                OpenWindowBridge { appDelegate.openWindowAction = $0 }
            }
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 860, height: 640)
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

/// Captures the `openWindow` action so the AppKit status item can reopen the
/// main and About windows.
private struct OpenWindowBridge: View {
    @Environment(\.openWindow) private var openWindow
    let register: (OpenWindowAction) -> Void

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .onAppear { register(openWindow) }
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
