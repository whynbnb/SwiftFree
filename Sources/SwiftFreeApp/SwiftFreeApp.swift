import SwiftUI
import AppKit
import Combine

/// Owns the shared monitor, settings, and menu bar status item for the whole
/// lifetime of the app.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let settings = AppSettings()
    let monitor = MemoryViewModel()

    fileprivate var openWindowAction: OpenWindowAction?
    private var statusBar: StatusBarController?
    private var cancellables: Set<AnyCancellable> = []

    func applicationWillFinishLaunching(_ notification: Notification) {
        // AppKit tooltips (including SwiftUI `.help`) read this value in
        // milliseconds. Store it in the app domain so a slower global value
        // does not override it.
        UserDefaults.standard.set(500, forKey: "NSInitialToolTipDelay")
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        applyTheme()
        monitor.startMonitoring()
        updateStatusBar()
        bindSettings()

        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async { [weak self] in
            NSApp.windows.first { $0.canBecomeMain && !($0 is NSPanel) }?.makeKeyAndOrderFront(nil)
            self?.updateAppMenuTitles()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !settings.menuBarEnabled
    }

    private func bindSettings() {
        settings.$theme
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.applyTheme() }
            .store(in: &cancellables)

        settings.$menuBarEnabled
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.updateStatusBar() }
            .store(in: &cancellables)

        settings.$language
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateAppMenuTitles()
                DispatchQueue.main.async { self?.updateAppMenuTitles() }
            }
            .store(in: &cancellables)
    }

    /// SwiftUI's `Commands` does not re-evaluate for an observed settings
    /// object, so the app menu titles are updated directly when the language
    /// changes.
    private func updateAppMenuTitles() {
        guard let appMenu = NSApp.mainMenu?.items.first?.submenu else { return }

        if let about = appMenu.items.first {
            about.title = settings.text("About SwiftFree", zh: "关于 SwiftFree")
        }
        if let settingsItem = appMenu.items.first(where: { $0.keyEquivalent == "," }) {
            settingsItem.title = settings.text("Settings…", zh: "设置…")
        }
        if let quit = appMenu.items.first(where: { $0.keyEquivalent.lowercased() == "q" }) {
            quit.title = settings.text("Quit SwiftFree", zh: "退出 SwiftFree")
        }
    }

    private func applyTheme() {
        switch settings.theme {
        case .system:
            NSApp.appearance = nil
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    private func updateStatusBar() {
        if settings.menuBarEnabled {
            guard statusBar == nil else { return }

            let controller = StatusBarController(monitor: monitor, settings: settings)
            controller.onOpenMain = { [weak self] in self?.openMainWindow() }
            controller.onOpenAbout = { [weak self] in self?.openAbout() }
            controller.onOpenSettings = { [weak self] in self?.openSettings() }
            statusBar = controller
        } else {
            statusBar?.remove()
            statusBar = nil

            let hasVisibleWindow = NSApp.windows.contains {
                $0.isVisible && $0.canBecomeMain && !($0 is NSPanel)
            }
            if !hasVisibleWindow && openWindowAction != nil {
                openMainWindow()
            }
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

    func openSettings() {
        openWindowAction?(id: "settings")
        NSApp.activate(ignoringOtherApps: true)
    }
}

@main
struct SwiftFreeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup("SwiftFree", id: "main") {
            ZStack {
                ContentView(vm: appDelegate.monitor, settings: appDelegate.settings)
                OpenWindowBridge { appDelegate.openWindowAction = $0 }
            }
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 860, height: 640)
        .commands {
            AppCommands(settings: appDelegate.settings)
        }

        Window("About SwiftFree", id: "about") {
            AboutView(settings: appDelegate.settings)
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 420, height: 420)

        Window("Settings", id: "settings") {
            SettingsView(settings: appDelegate.settings)
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 460, height: 800)

        Window("Help", id: "help") {
            HelpView(settings: appDelegate.settings)
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 700, height: 560)
    }
}

/// Captures the `openWindow` action so the AppKit status item can reopen the
/// main, About, and Settings windows.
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
    @ObservedObject var settings: AppSettings
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button(settings.text("About SwiftFree", zh: "关于 SwiftFree")) {
                openWindow(id: "about")
            }
        }

        CommandGroup(replacing: .appSettings) {
            Button(settings.text("Settings…", zh: "设置…")) {
                openWindow(id: "settings")
            }
            .keyboardShortcut(",", modifiers: .command)
        }

        CommandGroup(replacing: .appTermination) {
            Button(settings.text("Quit SwiftFree", zh: "退出 SwiftFree")) {
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: .command)
        }
    }
}
