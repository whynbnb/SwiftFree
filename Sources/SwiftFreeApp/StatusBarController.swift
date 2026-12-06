import AppKit
import Combine
import SwiftFreeCore

/// Owns the status item in the menu bar.
///
/// Using `NSStatusItem` directly keeps the item visible and the title
/// up-to-date on every refresh. The controller is created and removed as the
/// "Show menu bar icon" setting changes.
@MainActor
final class StatusBarController: NSObject {
    private let monitor: MemoryViewModel
    private let settings: AppSettings
    private let statusItem: NSStatusItem
    private let menu = NSMenu()
    private var summaryItem: NSMenuItem!
    private var lockItem: NSMenuItem!
    private var intervalItems: [NSMenuItem] = []
    private var cancellables: Set<AnyCancellable> = []

    var onOpenMain: (() -> Void)?
    var onOpenAbout: (() -> Void)?
    var onOpenSettings: (() -> Void)?

    init(monitor: MemoryViewModel, settings: AppSettings) {
        self.monitor = monitor
        self.settings = settings
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        configureButton()
        configureMenu()
        observeMonitor()
        updateContent()
    }

    func remove() {
        cancellables.removeAll()
        NSStatusBar.system.removeStatusItem(statusItem)
    }

    private func configureButton() {
        guard let button = statusItem.button else { return }

        let image = NSImage(systemSymbolName: metricSymbol, accessibilityDescription: "SwiftFree")
        image?.isTemplate = true
        button.image = image
        button.imagePosition = .imageLeading
        button.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        button.toolTip = settings.text("SwiftFree memory monitor", zh: "SwiftFree 内存监视器")
    }

    /// The icon hints at the selected metric: a memory chip for usage and a
    /// gauge for pressure.
    private var metricSymbol: String {
        switch settings.menuBarMetric {
        case .memory:
            return "memorychip"
        case .pressure:
            return "gauge.with.dots.needle.50percent"
        }
    }

    private func configureMenu() {
        menu.autoenablesItems = false
        menu.removeAllItems()

        summaryItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        summaryItem.isEnabled = false
        menu.addItem(summaryItem)
        menu.addItem(.separator())

        let intervalRoot = NSMenuItem(
            title: settings.text("Refresh Interval", zh: "刷新间隔"),
            action: nil,
            keyEquivalent: ""
        )
        let intervalMenu = NSMenu()
        intervalItems = []

        for seconds in [1, 2, 5, 10] {
            let item = NSMenuItem(
                title: settings.intervalTitle(TimeInterval(seconds)),
                action: #selector(selectInterval(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.tag = seconds
            intervalMenu.addItem(item)
            intervalItems.append(item)
        }

        intervalRoot.submenu = intervalMenu
        menu.addItem(intervalRoot)

        let refreshItem = NSMenuItem(
            title: settings.text("Refresh Now", zh: "立即刷新"),
            action: #selector(refreshNow),
            keyEquivalent: ""
        )
        refreshItem.target = self
        menu.addItem(refreshItem)

        lockItem = NSMenuItem(title: "", action: #selector(toggleLock), keyEquivalent: "")
        lockItem.target = self
        menu.addItem(lockItem)

        menu.addItem(.separator())

        let openItem = NSMenuItem(
            title: settings.text("Open Main Window", zh: "打开主界面"),
            action: #selector(openMain),
            keyEquivalent: ""
        )
        openItem.target = self
        menu.addItem(openItem)

        let activityItem = NSMenuItem(
            title: settings.text("Activity Monitor", zh: "活动监视器"),
            action: #selector(openActivityMonitor),
            keyEquivalent: ""
        )
        activityItem.target = self
        menu.addItem(activityItem)

        let settingsItem = NSMenuItem(
            title: settings.text("Settings…", zh: "设置…"),
            action: #selector(showPreferences),
            keyEquivalent: ""
        )
        settingsItem.target = self
        menu.addItem(settingsItem)
        settingsItem.image = nil

        let aboutItem = NSMenuItem(
            title: settings.text("About", zh: "关于"),
            action: #selector(openAbout),
            keyEquivalent: ""
        )
        aboutItem.target = self
        menu.addItem(aboutItem)

        menu.addItem(.separator())

        let restartItem = NSMenuItem(
            title: settings.text("Restart", zh: "重启"),
            action: #selector(restart),
            keyEquivalent: ""
        )
        restartItem.target = self
        menu.addItem(restartItem)

        let quitItem = NSMenuItem(
            title: settings.text("Quit", zh: "退出"),
            action: #selector(quit),
            keyEquivalent: ""
        )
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

        settings.$language
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.rebuildMenu() }
            .store(in: &cancellables)

        settings.$menuBarMetric
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.configureButton()
                self?.updateContent()
            }
            .store(in: &cancellables)
    }

    private func rebuildMenu() {
        configureButton()
        configureMenu()
        updateContent()
    }

    private func updateContent() {
        guard let info = monitor.info else {
            setStatusTitle(
                "—",
                color: .secondaryLabelColor,
                symbol: metricSymbol,
                accessibilityLabel: settings.text("SwiftFree memory monitor", zh: "SwiftFree 内存监视器")
            )
            summaryItem.title = settings.text("Collecting…", zh: "正在采集…")
            updateMenuState()
            return
        }

        let usedPercent = Int(info.usedPercent.rounded())
        let used = MemoryInfo.humanReadable(info.usedKB)
        let total = MemoryInfo.humanReadable(info.totalKB)
        let pressure = info.pressureLevel
        let pressurePercent = info.pressurePercent.map { Int($0.rounded()) }
        let pressurePercentSuffix = pressurePercent.map { " · \($0)%" } ?? ""
        let pressureDetailSuffix = pressurePercent.map { " (\($0)%)" } ?? ""
        let pressureDetailSuffixZh = pressurePercent.map { "（\($0)%）" } ?? ""

        switch settings.menuBarMetric {
        case .memory:
            setStatusTitle(
                "\(usedPercent)%",
                color: memoryMenuBarColor(info.usedPercent),
                symbol: metricSymbol,
                accessibilityLabel: settings.text(
                    "SwiftFree memory used \(usedPercent)%, pressure \(pressure.title(settings))",
                    zh: "SwiftFree 内存已用 \(usedPercent)%，压力\(pressure.title(settings))"
                )
            )
            statusItem.button?.toolTip = settings.text(
                "SwiftFree · Memory used \(usedPercent)% (\(used) of \(total))\nPressure: \(pressure.title(settings))",
                zh: "SwiftFree · 已用内存 \(usedPercent)%（\(used) / \(total)）\n内存压力：\(pressure.title(settings))"
            )
            summaryItem.title = settings.text(
                "Used \(usedPercent)% · \(used) of \(total)",
                zh: "已用 \(usedPercent)% · \(used) / \(total)"
            )

        case .pressure:
            setStatusTitle(
                pressurePercent.map { "\($0)%" } ?? "—",
                color: pressure.menuBarColor,
                symbol: metricSymbol,
                accessibilityLabel: settings.text(
                    "SwiftFree memory pressure \(pressure.title(settings))" + (pressurePercent.map { ", \($0)%" } ?? ""),
                    zh: "SwiftFree 内存压力\(pressure.title(settings))" + (pressurePercent.map { "，\($0)%" } ?? "")
                )
            )
            statusItem.button?.toolTip = settings.text(
                "SwiftFree · Memory pressure: \(pressure.title(settings))" + pressureDetailSuffix,
                zh: "SwiftFree · 内存压力：\(pressure.title(settings))" + pressureDetailSuffixZh
            )
            summaryItem.title = settings.text(
                "Pressure \(pressure.title(settings))" + pressurePercentSuffix,
                zh: "内存压力 \(pressure.title(settings))" + pressurePercentSuffix
            )
        }

        updateMenuState()
    }

    private func setStatusTitle(
        _ title: String,
        color: NSColor,
        symbol: String,
        accessibilityLabel: String
    ) {
        guard let button = statusItem.button else { return }
        button.image = makeStatusImage(symbol: symbol, title: title, color: color)
        button.imagePosition = .imageOnly
        button.title = ""
        button.setAccessibilityLabel(accessibilityLabel)
    }

    /// Draws the icon and percentage into one non-template image so the
    /// metric colour survives the menu bar's vibrant/template rendering.
    private func makeStatusImage(symbol: String, title: String, color: NSColor) -> NSImage {
        let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
        ]
        let textSize = (title as NSString).size(withAttributes: attributes)

        let symbolConfiguration = NSImage.SymbolConfiguration(
            pointSize: NSFont.systemFontSize,
            weight: .regular
        )
        .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
        let icon = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(symbolConfiguration) ?? NSImage(size: .zero)
        let iconSize = icon.size
        let gap: CGFloat = 4
        let height = max(NSStatusBar.system.thickness, iconSize.height, textSize.height)
        let width = ceil(iconSize.width + gap + textSize.width)

        let image = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            icon.draw(
                in: NSRect(
                    x: 0,
                    y: (height - iconSize.height) / 2,
                    width: iconSize.width,
                    height: iconSize.height
                )
            )
            (title as NSString).draw(
                at: NSPoint(x: iconSize.width + gap, y: (height - textSize.height) / 2),
                withAttributes: attributes
            )
            return true
        }
        image.isTemplate = false
        return image
    }

    /// Green below 50%, orange up to 80%, red above. The thresholds match the
    /// Overview usage bar; orange replaces menu-bar yellow for legibility.
    private func memoryMenuBarColor(_ percent: Double) -> NSColor {
        if percent > 80 { return .systemRed }
        if percent > 50 { return .systemOrange }
        return .systemGreen
    }

    private func updateMenuState() {
        for item in intervalItems {
            item.state = TimeInterval(item.tag) == monitor.interval ? .on : .off
        }
        lockItem.state = monitor.isLocked ? .on : .off
        lockItem.title = monitor.isLocked
            ? settings.text("Unlock Updates", zh: "解锁刷新")
            : settings.text("Lock Updates", zh: "锁定刷新")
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

    @objc private func openActivityMonitor() {
        let url = URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    @objc private func openAbout() {
        onOpenAbout?()
    }

    @objc private func showPreferences() {
        onOpenSettings?()
    }

    @objc private func restart() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(
            at: Bundle.main.bundleURL,
            configuration: configuration
        ) { _, error in
            guard error == nil else { return }
            DispatchQueue.main.async {
                NSApp.terminate(nil)
            }
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
