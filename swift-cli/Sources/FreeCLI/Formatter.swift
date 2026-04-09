import Foundation

/// Output formatting for memory info — table, CSV, TSV.
enum Formatter {

    // MARK: - ANSI Colors
    private static let isColor: Bool = isatty(STDOUT_FILENO) != 0

    private static let HDR      = isColor ? "\u{1b}[1;37m"  : ""
    private static let HDR_OFF  = isColor ? "\u{1b}[22;37m" : ""
    private static let KEY      = isColor ? "\u{1b}[36m"    : ""
    private static let RED      = isColor ? "\u{1b}[31m"    : ""
    private static let RED_DIM  = isColor ? "\u{1b}[2;31m"  : ""
    private static let BOLD_RED = isColor ? "\u{1b}[1;31m"  : ""
    private static let GREEN    = isColor ? "\u{1b}[32m"    : ""
    private static let BOLD_GRN = isColor ? "\u{1b}[1;32m"  : ""
    private static let DIM      = isColor ? "\u{1b}[22;90m" : ""
    private static let UL       = isColor ? "\u{1b}[4m"     : ""
    private static let UL_OFF   = isColor ? "\u{1b}[24m"    : ""
    private static let END      = isColor ? "\u{1b}[0m"     : ""

    // MARK: - Human-readable unit
    static func human(_ kb: UInt64) -> String {
        if kb >= 1_073_741_824 {
            return String(format: "%.1f Ti", Double(kb) / 1_048_576.0 / 1024.0)
        } else if kb >= 1_048_576 {
            return String(format: "%.1f Gi", Double(kb) / 1_048_576.0)
        } else if kb >= 1024 {
            return String(format: "%.1f Mi", Double(kb) / 1024.0)
        } else {
            return "\(kb) Ki"
}
    }

    // MARK: - Right-pad helper
    private static func rpad(_ s: String, _ w: Int) -> String {
        s.count >= w ? s : s + String(repeating: " ", count: w - s.count)
    }
    private static func lpad(_ s: String, _ w: Int) -> String {
        s.count >= w ? s : String(repeating: " ", count: w - s.count) + s
    }

    // MARK: - Table
    static func printTable(_ m: MemoryInfo) {
        let h = human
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
        print("  \(DIM)\(rpad("", 8)) \(lpad("hardware", W)) \(lpad("wired", W)) \(lpad("compressed", W)) \(UL)\(lpad("app", W))\(UL_OFF) \(UL)\(lpad("purgeable", W))\(UL_OFF) \(UL)\(lpad("cache", W))\(UL_OFF)\(lpad("available", W))\(END)")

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
}
