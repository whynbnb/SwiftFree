import AppKit
import Combine
import SwiftFreeCore

/// Owns the status item in the menu bar.
///
/// Using `NSStatusItem` directly keeps the item visible and the title
/// up-to-date on every refresh, including on systems where SwiftUI's
/// `MenuBarExtra` is hidden by a menu bar manager.
@MainActor
final class StatusBarController: NSObject {
    private let monitor: MemoryViewModel
    private let statusItem: NSStatusItem
    private let menu = NSMenu()
    private let summaryItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let intervalMenu = NSMenu()
    private var intervalItems: [NSMenuItem] = []
    private let lockItem = NSMenuItem(title: "Lock Updates", action: nil, keyEquivalent: "")
    private var cancellables: Set<AnyCancellable> = []

    var onOpenMain: (() -> Void)?
    var onOpenAbout: (() -> Void)?

    init(monitor: MemoryViewModel) {
        self.monitor = monitor
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        configureButton()
        configureMenu()
        observeMonitor()
        updateContent()
    }

    private func configureButton() {
        guard let button = statusItem.button else { return }

        let image = NSImage(systemSymbolName: "memorychip", accessibilityDescription: "SwiftFree")
        image?.isTemplate = true
        button.image = image
        button.imagePosition = .imageLeading
        button.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        button.toolTip = "SwiftFree memory monitor"
    }

    private func configureMenu() {
        menu.autoenablesItems = false

        summaryItem.isEnabled = false
        menu.addItem(summaryItem)
        menu.addItem(.separator())

        let intervalRoot = NSMenuItem(title: "Refresh Interval", action: nil, keyEquivalent: "")
        intervalRoot.submenu = intervalMenu
        menu.addItem(intervalRoot)

        for seconds in [1, 2, 5, 10] {
            let item = NSMenuItem(
                title: seconds == 1 ? "1 second" : "\(seconds) seconds",
                action: #selector(selectInterval(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.tag = seconds
            intervalMenu.addItem(item)
            intervalItems.append(item)
        }

        let refreshItem = NSMenuItem(title: "Refresh Now", action: #selector(refreshNow), keyEquivalent: "")
        refreshItem.target = self
        menu.addItem(refreshItem)

        lockItem.target = self
        lockItem.action = #selector(toggleLock)
        menu.addItem(lockItem)

        menu.addItem(.separator())

        let openItem = NSMenuItem(title: "Open SwiftFree", action: #selector(openMain), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        let aboutItem = NSMenuItem(title: "About SwiftFree", action: #selector(openAbout), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit SwiftFree", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func observeMonitor() {
        monitor.$info
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.updateContent() }
            .store(in: &cancellables)

        monitor.$interval
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.updateContent() }
            .store(in: &cancellables)

        monitor.$isLocked
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.updateContent() }
            .store(in: &cancellables)
    }

    private func updateContent() {
        guard let info = monitor.info else {
            statusItem.button?.title = " —"
            summaryItem.title = "Collecting…"
            updateMenuState()
            return
        }

        statusItem.button?.title = " \(Int(info.usedPercent.rounded()))%"
        summaryItem.title = "Used \(Int(info.usedPercent.rounded()))% · "
            + "\(MemoryInfo.humanReadable(info.usedKB)) of \(MemoryInfo.humanReadable(info.totalKB))"
        updateMenuState()
    }

    private func updateMenuState() {
        for item in intervalItems {
            item.state = TimeInterval(item.tag) == monitor.interval ? .on : .off
        }
        lockItem.state = monitor.isLocked ? .on : .off
        lockItem.title = monitor.isLocked ? "Unlock Updates" : "Lock Updates"
    }

    @objc private func selectInterval(_ sender: NSMenuItem) {
        monitor.updateInterval(TimeInterval(sender.tag))
    }

    @objc private func refreshNow() {
        monitor.refresh()
    }

    @objc private func toggleLock() {
        monitor.toggleLock()
    }

    @objc private func openMain() {
        onOpenMain?()
    }

    @objc private func openAbout() {
        onOpenAbout?()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
