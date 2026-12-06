import SwiftUI

/// The identity relationships shown in the Overview's Detail section.
///
/// Each case groups the fields that sum to a value. The picker selects one
/// identity, and the Detail grid highlights its terms while dimming the rest.
enum MemoryIdentity: String, CaseIterable, Identifiable {
    case total
    case used
    case reusable
    case available

    var id: String { rawValue }

    func title(chinese: Bool) -> String {
        switch self {
        case .total: return chinese ? "总量" : "Total"
        case .used: return chinese ? "已用" : "Used"
        case .reusable: return chinese ? "可回收" : "Reusable"
        case .available: return chinese ? "可用" : "Available"
        }
    }

    var color: Color {
        switch self {
        case .total: return .primary
        case .used: return .red
        case .reusable, .available: return .green
        }
    }

    /// `used` is approximate because the counters are sampled at slightly
    /// different moments; the other identities are exact by construction.
    var relation: String {
        self == .used ? "≈" : "="
    }

    /// Detail-grid terms that belong to this identity.
    var detailTerms: Set<String> {
        switch self {
        case .total: return []
        case .used: return ["hardware", "wired", "compressed", "app"]
        case .reusable: return ["purgeable", "cache", "available"]
        case .available: return ["available"]
        }
    }

    /// vm_stat-summary terms that belong to this identity.
    var vmStatTerms: Set<String> {
        self == .available ? ["free", "throt"] : []
    }

    /// `total` is an Overview-level identity, so it does not dim the grid.
    var dimsDetail: Bool {
        self != .total
    }

    /// Terms rendered in the equation strip, with the same colours used by the
    /// grid. Localized names are used for the aggregate terms.
    func terms(chinese: Bool) -> [(text: String, color: Color)] {
        switch self {
        case .total:
            return [
                (chinese ? "已用" : "Used", .red),
                (chinese ? "可回收" : "Reusable", .green),
            ]
        case .used:
            return [
                ("hardware", .red.opacity(0.6)),
                ("wired", .red),
                ("compressed", .red),
                ("app", .red),
            ]
        case .reusable:
            return [
                ("purgeable", .green),
                ("cache", .green),
                ("available", .green),
            ]
        case .available:
            return [
                ("free", .green),
                ("throt", .green),
            ]
        }
    }
}
