import Foundation
import SwiftFreeCore

/// JSON payload written by the toolbar's "Export Current State…" action.
struct StateExport: Encodable {
    struct Summary: Encodable {
        let totalKB: UInt64
        let usedKB: UInt64
        let usedPercent: Double
        let reusableKB: UInt64
        let swapTotalKB: UInt64
        let swapUsedKB: UInt64
        let swapFreeKB: UInt64
        let swapUsedPercent: Double
        let pressureLevel: Int
        let pressurePercent: Double?
    }

    struct ProcessRow: Encodable {
        let name: String
        let command: String
        let pids: [Int32]
        let memoryKB: UInt64
        let elapsed: String
        let processCount: Int
    }

    let exportedAt: Date
    let appVersion: String?
    let summary: Summary
    let memory: MemoryInfo
    let processGrouping: String
    let usesPhysicalFootprint: Bool
    let precise: Bool
    let processesUpdated: Date?
    let processes: [ProcessRow]
}
