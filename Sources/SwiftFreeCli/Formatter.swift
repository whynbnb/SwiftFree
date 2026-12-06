import Foundation
import SwiftFreeCore

/// Output formatting for memory info — table, CSV, TSV.
enum Formatter {

    // MARK: - ANSI Colors
    private static let isColor: Bool = {
        guard isatty(STDOUT_FILENO) != 0 else { return false }
        return (ProcessInfo.processInfo.environment["NO_COLOR"] ?? "").isEmpty
    }()

    private static let HDR      = isColor ? "\u{1b}[1;37m"  : ""
    private static let HDR_OFF  = isColor ? "\u{1b}[22;37m" : ""
    private static let KEY      = isColor ? "\u{1b}[36m"    : ""
    private static let RED      = isColor ? "\u{1b}[31m"    : ""
    private static let RED_DIM  = isColor ? "\u{1b}[2;31m"  : ""
    private static let BOLD_RED = isColor ? "\u{1b}[1;31m"  : ""
    private static let GREEN    = isColor ? "\u{1b}[32m"    : ""
    private static let BOLD_GRN = isColor ? "\u{1b}[1;32m"  : ""
    private static let MAGENTA  = isColor ? "\u{1b}[35m"    : ""
    private static let DIM      = isColor ? "\u{1b}[22;90m" : ""
    private static let UL       = isColor ? "\u{1b}[4m"     : ""
    private static let UL_OFF   = isColor ? "\u{1b}[24m"    : ""
    private static let END      = isColor ? "\u{1b}[0m"     : ""

    // MARK: - Right-pad helper
    private static func rpad(_ s: String, _ w: Int) -> String {
        s.count >= w ? s : s + String(repeating: " ", count: w - s.count)
    }
    private static func lpad(_ s: String, _ w: Int) -> String {
        s.count >= w ? s : String(repeating: " ", count: w - s.count) + s
    }

    // MARK: - Table
    static func printTable(_ m: MemoryInfo) {
        let h = MemoryInfo.humanReadable
        let W = 10 // column width

        print("")
        // Header
        print("  \(HDR_OFF)\(rpad("", 8)) \(lpad("total", W)) \(lpad("used", W)) \(lpad("reusable", W))\(END)")

        // Mem row
        print("  \(KEY)\(rpad("Mem:", 8))\(END) \(HDR)\(lpad(h(m.totalKB), W))\(END) \(BOLD_RED)\(lpad(h(m.usedKB), W))\(END) \(BOLD_GRN)\(lpad(h(m.reusableKB), W))\(END)\(DIM) (=purgeable + cache + available)\(END)")

        // Swap row
        print("  \(KEY)\(rpad("Swap:", 8))\(END) \(lpad(h(m.swapTotalKB), W)) \(lpad(h(m.swapUsedKB), W)) \(lpad(h(m.swapFreeKB), W))")

        print("")

        // Detail header
        print("")
        print("  \(DIM)\(rpad("", 8)) \(lpad("hardware", W)) \(lpad("wired", W)) \(lpad("compressed", W)) \(UL)\(lpad("app", W))\(UL_OFF) \(UL)\(lpad("purgeable", W))\(UL_OFF) \(UL)\(lpad("cache", W))\(UL_OFF) \(lpad("available", W))\(END)")

        // Detail values
        print("  \(KEY)\(rpad("Detail:", 8))\(END) \(RED_DIM)\(lpad(h(m.hardwareKB), W))\(END) \(RED)\(lpad(h(m.kernelKB), W))\(END) \(RED)\(lpad(h(m.compressedKB), W))\(END) \(RED)\(lpad(h(m.appKB), W))\(END) \(GREEN)\(lpad(h(m.purgeableKB), W))\(END) \(GREEN)\(lpad(h(m.cacheKB), W))\(END) \(GREEN)\(lpad(h(m.availableKB), W))\(END)\(DIM) (=free + throt)\(END)")

        // vm_stat header
        print("")
        print("  \(DIM)\(rpad("", 8)) \(lpad("hardware", W)) \(lpad("wired", W)) \(lpad("compressed", W)) \(UL)\(lpad("active", W))\(UL_OFF) \(UL)\(lpad("inactive", W))\(UL_OFF) \(UL)\(lpad("spec", W))\(UL_OFF) \(lpad("free", W)) \(lpad("throt", W))\(END)")

        // vm_stat values
        print("  \(DIM)\(rpad("vm_stat", 8)) \(lpad(h(m.hardwareKB), W)) \(lpad(h(m.wiredKB), W)) \(lpad(h(m.compOccupiedKB), W)) \(lpad(h(m.activeKB), W)) \(lpad(h(m.inactiveKB), W)) \(lpad(h(m.speculativeKB), W))\(END) \(GREEN)\(lpad(h(m.freeKB), W))\(END) \(GREEN)\(lpad(h(m.throttledKB), W))\(END)")

        // Compress header + values
        print("  \(DIM)\(rpad("", 8)) \(lpad("", W)) \(lpad("", W)) \(lpad("compressed", W)) \(lpad("original", W)) \(lpad("ratio", W)) \(lpad("saved", W)) \(lpad("", W))\(END)")
        print("  \(DIM)\(rpad("", 8)) \(lpad("", W)) \(lpad("", W)) \(lpad(h(m.compOccupiedKB), W)) \(lpad(h(m.compStoredKB), W)) \(lpad("\(m.compRatio)%", W)) \(lpad(h(m.compSavedKB), W)) \(lpad("", W))\(END)")

        print("")
    }

    // MARK: - CSV
    static func printCSV(_ m: MemoryInfo, header: Bool) {
        if header {
            print("used,reusable,wired,compressed,app,purgeable,cache,available,vm-wired,vm-compressed,vm-active,vm-inactive,vm-spec,vm-free,vm-throt,swap-total,swap-used,swap-free,compress-stored,compress-occupied,compress-saved")
        }
        print("\(m.usedKB),\(m.reusableKB),\(m.wiredKB),\(m.compOccupiedKB),\(m.appKB),\(m.purgeableKB),\(m.cacheKB),\(m.availableKB),\(m.wiredKB),\(m.compOccupiedKB),\(m.activeKB),\(m.inactiveKB),\(m.speculativeKB),\(m.freeKB),\(m.throttledKB),\(m.swapTotalKB),\(m.swapUsedKB),\(m.swapFreeKB),\(m.compStoredKB),\(m.compOccupiedKB),\(m.compSavedKB)")
    }

    // MARK: - TSV
    static func printTSV(_ m: MemoryInfo, header: Bool) {
        if header {
            print("used\treusable\twired\tcompressed\tapp\tpurgeable\tcache\tavailable\tvm-wired\tvm-compressed\tvm-active\tvm-inactive\tvm-spec\tvm-free\tvm-throt\tswap-total\tswap-used\tswap-free\tcompress-stored\tcompress-occupied\tcompress-saved")
        }
        print("\(m.usedKB)\t\(m.reusableKB)\t\(m.wiredKB)\t\(m.compOccupiedKB)\t\(m.appKB)\t\(m.purgeableKB)\t\(m.cacheKB)\t\(m.availableKB)\t\(m.wiredKB)\t\(m.compOccupiedKB)\t\(m.activeKB)\t\(m.inactiveKB)\t\(m.speculativeKB)\t\(m.freeKB)\t\(m.throttledKB)\t\(m.swapTotalKB)\t\(m.swapUsedKB)\t\(m.swapFreeKB)\t\(m.compStoredKB)\t\(m.compOccupiedKB)\t\(m.compSavedKB)")
    }

    // MARK: - Expert
    static func printExpert(_ m: MemoryInfo) {
        let h = MemoryInfo.humanReadable
        let W = 10

        // Compressor detail from vm.compressor_* sysctls and decompressions.
        print("  \(DIM)\(rpad("", 8)) \(lpad("", W)) \(lpad("", W)) \(lpad("acc-out", W)) \(lpad("acc-in", W)) \(lpad("acc-ratio", W)) \(lpad("", W)) \(lpad("decompress", W)) \(lpad("pool-limit", W))\(END)")
        print("  \(KEY)\(rpad("comp:", 8))\(END) \(DIM)\(lpad("", W)) \(lpad("", W)) \(lpad(h(m.compOutputKB), W)) \(lpad(h(m.compInputKB), W)) \(lpad("\(m.compAccRatio)%", W)) \(lpad("", W)) \(lpad(h(m.decompressedKB), W)) \(lpad(h(m.compPoolKB), W))\(END)")

        // Cumulative disk and swap I/O sizes.
        print("")
        print("  \(DIM)\(rpad("", 8)) \(lpad("page-in", W)) \(lpad("page-out", W)) \(lpad("swap-in", W)) \(lpad("swap-out", W))\(END)")
        print("  \(KEY)\(rpad("disk:", 8))\(END) \(DIM)\(lpad(h(m.pageInsKB), W)) \(lpad(h(m.pageOutsKB), W)) \(lpad(h(m.swapInsKB), W)) \(lpad(h(m.swapOutsKB), W))\(END)")

        // Reclaim pipeline and watermarks from vm.page_* sysctls.
        print("")
        print("  \(DIM)\(rpad("", 8)) \(lpad("pageable-I", W)) \(lpad("reusable", W)) \(lpad("cleaned", W)) \(lpad("", W)) \(lpad("", W)) \(lpad("cache-min", W)) \(lpad("free-target", W)) \(lpad("free-want", W))\(END)")
        print("  \(KEY)\(rpad("pageq:", 8))\(END) \(DIM)\(lpad(h(m.pageableInternalKB), W)) \(lpad(h(m.reusablePagesKB), W)) \(lpad(h(m.cleanedKB), W)) \(lpad("", W)) \(lpad("", W)) \(lpad(h(m.fileCacheMinKB), W)) \(lpad(h(m.pageFreeTargetKB), W)) \(lpad("\(m.freeWanted)", W))\(END)")

        // Uncategorized shared/realtime and page lifecycle counters.
        print("")
        print("  \(DIM)\(rpad("", 8)) \(lpad("shared-reg", W)) \(lpad("realtime", W)) \(lpad("", W)) \(lpad("reactiv", W)) \(lpad("purged", W))\(END)")
        print("  \(KEY)\(rpad("misc:", 8))\(END) \(DIM)\(lpad(h(m.sharedRegionKB), W)) \(lpad(h(m.realtimeKB), W)) \(lpad("", W)) \(lpad(h(m.reactivatedKB), W)) \(lpad(h(m.purgedKB), W))\(END)")

        // Fault counters stay as event counts, not byte sizes.
        print("")
        print("  \(DIM)\(rpad("", 8)) \(lpad("tfault", W)) \(lpad("cow", W)) \(lpad("zero-fill", W))\(END)")
        print("  \(KEY)\(rpad("faults:", 8))\(END) \(DIM)\(lpad(formatCount(m.faults), W)) \(lpad(formatCount(m.copyOnWrite), W)) \(lpad(formatCount(m.zeroFilled), W))\(END)")
    }

    // MARK: - Top processes
    static func printTop(_ snapshot: ProcessSnapshot) {
        guard !snapshot.processes.isEmpty else { return }

        let label = snapshot.usesPhysicalFootprint ? "MEM" : "RSS"
        let suffix = snapshot.precise ? " (precise)" : ""
        print("")
        if snapshot.grouping == .none {
            print("  \(UL)Top \(snapshot.processes.count) processes by \(label) (ungrouped)\(suffix)\(UL_OFF)")
        } else {
            print("  \(UL)Top \(snapshot.processes.count) processes by \(label) with --group \(snapshot.grouping.rawValue)\(suffix)\(UL_OFF)")
        }
        print("")

        if snapshot.grouping == .none {
            print("  \(DIM)\(lpad(label, 10))  \(lpad("ELAPSED", 11))  \(lpad("PID", 6))  COMMAND\(END)")
            for process in snapshot.processes {
                let color = memoryColor(process.memoryKB)
                let pid = process.pids.first ?? 0
                print("  \(color)\(lpad(MemoryInfo.humanReadable(process.memoryKB), 10))\(END)  \(lpad(process.elapsed, 11))  \(lpad(String(pid), 6))  \(DIM)\(process.command)\(END)")
            }
        } else {
            print("  \(DIM)\(lpad(label, 10))  \(lpad("ELAPSED", 11))  \(lpad("CNT", 5))  \(rpad("PID", 20))  COMMAND\(END)")
            for process in snapshot.processes {
                let color = memoryColor(process.memoryKB)
                print("  \(color)\(lpad(MemoryInfo.humanReadable(process.memoryKB), 10))\(END)  \(lpad(process.elapsed, 11))  \(lpad(String(process.processCount), 5))  \(DIM)\(rpad(pidList(process.pids), 20))\(END)  \(DIM)\(process.command)\(END)")
            }
        }
        print("")
    }

    private static func pidList(_ pids: [Int32]) -> String {
        let visible = pids.prefix(2).map(String.init).joined(separator: "|")
        return pids.count > 2 ? visible + "|..." : visible
    }

    private static func memoryColor(_ kb: UInt64) -> String {
        guard isColor else { return "" }
        let mb = kb / 1024
        if mb >= 1024 { return BOLD_RED }
        if mb >= 500 { return MAGENTA }
        if mb >= 100 { return "\u{1b}[33m" }
        return GREEN
    }

    private static func formatCount(_ value: UInt64) -> String {
        if value >= 1_073_741_824 {
            return String(format: "%.1f G", Double(value) / 1_073_741_824)
        }
        if value >= 1_048_576 {
            return String(format: "%.1f M", Double(value) / 1_048_576)
        }
        if value >= 1_024 {
            return String(format: "%.1f K", Double(value) / 1_024)
        }
        return "\(value)"
    }
}
