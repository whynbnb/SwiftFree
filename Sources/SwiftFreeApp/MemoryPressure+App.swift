import AppKit
import SwiftUI
import SwiftFreeCore

/// Presentation helpers for the kernel's memory-pressure state.
extension MemoryPressureLevel {
    /// Accent used by badges and the pressure bar. Orange stands in for the
    /// Activity Monitor yellow so it stays legible on light backgrounds.
    var color: Color {
        switch self {
        case .normal: return .green
        case .warning: return .orange
        case .critical: return .red
        }
    }

    /// Menu bar tint. `systemYellow` is too bright on a light menu bar, so the
    /// warning state uses orange as well.
    var menuBarColor: NSColor {
        switch self {
        case .normal: return .systemGreen
        case .warning: return .systemOrange
        case .critical: return .systemRed
        }
    }

    @MainActor
    func title(_ settings: AppSettings) -> String {
        switch self {
        case .normal: return settings.text("Normal", zh: "正常")
        case .warning: return settings.text("Warning", zh: "警告")
        case .critical: return settings.text("Critical", zh: "严重")
        }
    }
}
