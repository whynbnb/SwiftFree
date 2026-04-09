import Foundation
import Darwin

/// Raw + computed memory statistics for macOS.
struct MemoryInfo {
    let pageSize: UInt64
    let free: UInt64
    let active: UInt64
    let inactive: UInt64
    let wired: UInt64
    let speculative: UInt64
let throttled: UInt64
    let purgeable: UInt64
    let fileBacked: UInt64
    let anonymous: UInt64
    let compressorStored: UInt64
    let compressorOccupied: UInt64
    let totalBytes: UInt64
    let usableBytes: UInt64
    let swapTotalKB: UInt64
    let swapUsedKB: UInt64
    let swapFreeKB: UInt64

    private var pkb: UInt64 { pageSize / 1024 }

    var totalKB: UInt64       { totalBytes / 1024 }
    var hardwareKB: UInt64    { usableBytes > 0 && totalBytes > usableBytes ? (totalBytes - usableBytes) / 1024 : 0}
    var freeKB: UInt64        { free * pkb }
    var activeKB: UInt64      { active * pkb }
    var inactiveKB: UInt64    { inactive * pkb }
    var wiredKB: UInt64       { wired * pkb }
    var speculativeKB: UInt64{ speculative * pkb }
    var throttledKB: UInt64   { throttled * pkb }
    var purgeableKB: UInt64   { purgeable * pkb}
    var fileBackedKB: UInt64  { fileBacked * pkb }
    var anonymousKB: UInt64   { anonymous * pkb }
    var compStoredKB: UInt64  { compressorStored * pkb }
    var compOccupiedKB: UInt64 { compressorOccupied * pkb }

    var kernelKB: UInt64     { wiredKB }
    var compressedKB: UInt64 { compOccupiedKB }
    var appKB: UInt64        { anonymousKB - purgeableKB }
    var cacheKB: UInt64      { fileBackedKB }
    var availableKB: UInt64  { freeKB + throttledKB }
    var reusableKB: UInt64   { purgeableKB + cacheKB + availableKB }
var usedKB: UInt64       { totalKB - reusableKB }
    var compSavedKB: UInt64{ compStoredKB > compOccupiedKB ? compStoredKB - compOccupiedKB : 0 }
    var compRatio: Int       { compStoredKB > 0 ? Int(compOccupiedKB * 100 / compStoredKB) : 0 }

    var usedPercent: Double  { totalKB > 0 ? Double(usedKB) / Double(totalKB) * 100 : 0 }
    var swapUsedPercent: Double { swapTotalKB > 0 ? Double(swapUsedKB) / Double(swapTotalKB) * 100 : 0 }

    static func collect() -> MemoryInfo {
        var vmStat = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(
MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        let hostPort = mach_host_self()
        let kr = withUnsafeMutablePointer(to: &vmStat) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(hostPort, HOST_VM_INFO64, $0, &count)
            }
        }
        guard kr == KERN_SUCCESS else { fatalError("host_statistics64 failed") }

        let pageSize = UInt64(vm_kernel_page_size)
        let totalBytes = UInt64(ProcessInfo.processInfo.physicalMemory)

        var usable: UInt64 = 0
        var usableSize = MemoryLayout<UInt64>.size
        sysctlbyname("hw.memsize_usable", &usable, &usableSize, nil, 0)

        var xsu = xsw_usage()
        var xsuSize = MemoryLayout<xsw_usage>.size
        sysctlbyname("vm.swapusage", &xsu, &xsuSize, nil, 0)

        return MemoryInfo(
            pageSize: pageSize,
            free: UInt64(vmStat.free_count),
            active: UInt64(vmStat.active_count),
            inactive: UInt64(vmStat.inactive_count),
            wired: UInt64(vmStat.wire_count),
            speculative: UInt64(vmStat.speculative_count),
            throttled: UInt64(vmStat.throttled_count),
            purgeable: UInt64(vmStat.purgeable_count),
            fileBacked: UInt64(vmStat.external_page_count),
            anonymous: UInt64(vmStat.internal_page_count),
            compressorStored: UInt64(vmStat.total_uncompressed_pages_in_compressor),
            compressorOccupied: UInt64(vmStat.compressor_page_count),
            totalBytes: totalBytes,
            usableBytes: usable,
            swapTotalKB: UInt64(xsu.xsu_total) / 1024,
            swapUsedKB: UInt64(xsu.xsu_used) / 1024,
            swapFreeKB: UInt64(xsu.xsu_avail) / 1024
        )
    }

    /// Format KB to human-readable string
    static func humanReadable(_ kb: UInt64) -> String {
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
}
