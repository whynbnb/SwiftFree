import Foundation
import Combine

enum AppTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }
}

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case chinese
    case english

    var id: String { rawValue }
}

/// Which value the menu bar item shows.
///
/// The number and the tint always describe the same metric, so a green item
/// never means "high memory usage" and a red item never means "normal
/// pressure".
enum MenuBarMetric: String, CaseIterable, Identifiable {
    case memory
    case pressure

    var id: String { rawValue }
}

/// User preferences persisted in `UserDefaults`.
///
/// The resolved language controls the in-app strings; technical metric names
/// such as `wired` and `compressed` intentionally stay in English to match the
/// CLI and the underlying system counters.
@MainActor
final class AppSettings: ObservableObject {
    @Published var theme: AppTheme {
        didSet { defaults.set(theme.rawValue, forKey: Keys.theme) }
    }

    @Published var language: AppLanguage {
        didSet { defaults.set(language.rawValue, forKey: Keys.language) }
    }

    @Published var menuBarEnabled: Bool {
        didSet { defaults.set(menuBarEnabled, forKey: Keys.menuBarEnabled) }
    }

    /// Metric shown by the menu bar item. Its label and colour both follow
    /// this choice.
    @Published var menuBarMetric: MenuBarMetric {
        didSet { defaults.set(menuBarMetric.rawValue, forKey: Keys.menuBarMetric) }
    }

    /// Whether the Processes page ranks by RSS instead of `phys_footprint`.
    @Published var processUseRSS: Bool {
        didSet { defaults.set(processUseRSS, forKey: Keys.processUseRSS) }
    }

    /// Whether grouped processes are deduplicated with `footprint`.
    @Published var processPrecise: Bool {
        didSet { defaults.set(processPrecise, forKey: Keys.processPrecise) }
    }

    /// Number of rows shown on the Processes page.
    @Published var processTopCount: Int {
        didSet { defaults.set(processTopCount, forKey: Keys.processTopCount) }
    }

    /// Whether the Overview shows the memory and swap usage bars.
    @Published var showUsageBars: Bool {
        didSet { defaults.set(showUsageBars, forKey: Keys.showUsageBars) }
    }

    /// Whether the Overview shows the memory pressure card.
    @Published var showMemoryPressure: Bool {
        didSet { defaults.set(showMemoryPressure, forKey: Keys.showMemoryPressure) }
    }

    /// Whether the vm_stat sidebar page and Overview summary are visible.
    @Published var showVMStat: Bool {
        didSet { defaults.set(showVMStat, forKey: Keys.showVMStat) }
    }

    private let defaults: UserDefaults

    private enum Keys {
        static let theme = "settings.theme"
        static let language = "settings.language"
        static let menuBarEnabled = "settings.menuBarEnabled"
        static let menuBarMetric = "settings.menuBarMetric"
        static let processUseRSS = "settings.processUseRSS"
        static let processPrecise = "settings.processPrecise"
        static let processTopCount = "settings.processTopCount"
        static let showUsageBars = "settings.showUsageBars"
        static let showMemoryPressure = "settings.showMemoryPressure"
        static let showVMStat = "settings.showVMStat"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        theme = AppTheme(rawValue: defaults.string(forKey: Keys.theme) ?? "") ?? .system
        language = AppLanguage(rawValue: defaults.string(forKey: Keys.language) ?? "") ?? .system
        menuBarEnabled = defaults.object(forKey: Keys.menuBarEnabled) as? Bool ?? true
        menuBarMetric = MenuBarMetric(rawValue: defaults.string(forKey: Keys.menuBarMetric) ?? "") ?? .memory
        processUseRSS = defaults.object(forKey: Keys.processUseRSS) as? Bool ?? false
        processPrecise = defaults.object(forKey: Keys.processPrecise) as? Bool ?? false
        processTopCount = min(max(defaults.object(forKey: Keys.processTopCount) as? Int ?? 15, 1), 200)
        showUsageBars = defaults.object(forKey: Keys.showUsageBars) as? Bool ?? true
        showMemoryPressure = defaults.object(forKey: Keys.showMemoryPressure) as? Bool ?? true
        showVMStat = defaults.object(forKey: Keys.showVMStat) as? Bool ?? true
    }

    /// The language used for in-app text, with `system` resolved from the
    /// preferred system language.
    var isChinese: Bool {
        switch language {
        case .system:
            return Locale.preferredLanguages.first?.lowercased().hasPrefix("zh") ?? false
        case .chinese:
            return true
        case .english:
            return false
        }
    }

    func text(_ english: String, zh chinese: String) -> String {
        isChinese ? chinese : english
    }

    func intervalTitle(_ interval: TimeInterval, short: Bool = false) -> String {
        if short {
            return "\(Int(interval))s"
        }
        if isChinese {
            return interval == 1 ? "1 秒" : "\(Int(interval)) 秒"
        }
        return interval == 1 ? "1 second" : "\(Int(interval)) seconds"
    }
}
