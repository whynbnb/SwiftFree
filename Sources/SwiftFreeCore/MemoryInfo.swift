import Foundation
import Darwin

/// The kernel's memory-pressure state.
///
/// `kern.memorystatus_vm_pressure_level` reports `1` (normal), `2` (warning),
/// or `4` (critical). The values are a state, not a percentage: the companion
/// `kern.memorystatus_level` sysctl supplies the free-memory percentage that
/// Activity Monitor plots.
public enum MemoryPressureLevel: Int, Sendable, Codable {
    case normal = 1
    case warning = 2
    case critical = 4

    /// Maps the raw sysctl value, tolerating intermediate/unknown values.
    public init(kernelValue: Int) {
        switch kernelValue {
        case 2, 3:
            self = .warning
        case 4...:
            self = .critical
        default:
            self = .normal
        }
    }
}

/// Raw and derived macOS memory statistics.
///
/// All derived values are expressed in kilobytes (KB). The model is shared by
/// the CLI and the SwiftUI app so both interfaces report identical metrics.
public struct MemoryInfo: Codable {
    // MARK: - Raw counters

    /// Kernel page size in bytes.
    public let pageSize: UInt64

    /// Page counters reported by `vm_statistics64`.
    public let free: UInt64
    public let active: UInt64
    public let inactive: UInt64
    public let wired: UInt64
    public let speculative: UInt64
    public let throttled: UInt64
    public let purgeable: UInt64
    public let fileBacked: UInt64
    public let anonymous: UInt64
    public let compressorStored: UInt64
    public let compressorOccupied: UInt64

    /// Additional cumulative `vm_statistics64` counters. These are raw event
    /// and page counts since boot, not byte sizes.
    public let zeroFilled: UInt64
    public let reactivations: UInt64
    public let pageIns: UInt64
    public let pageOuts: UInt64
    public let faults: UInt64
    public let copyOnWrite: UInt64
    public let lookups: UInt64
    public let hits: UInt64
    public let purges: UInt64
    public let decompressions: UInt64
    public let compressions: UInt64
    public let swapIns: UInt64
    public let swapOuts: UInt64

    /// sysctl values in bytes.
    public let totalBytes: UInt64
    public let usableBytes: UInt64

    /// Byte-level compressor counters from `vm.compressor_*` sysctls.
    public let compressorInputBytes: UInt64
    public let compressorCompressedBytes: UInt64
    public let compressorPoolSizeBytes: UInt64

    /// Reclaim pipeline counters from `vm.page_*` and `vm.vm_page_*` sysctls.
    /// All values in this group are page counts.
    public let pageableInternalPages: UInt64
    public let reusablePages: UInt64
    public let realtimePages: UInt64
    public let sharedRegionPages: UInt64
    public let cleanedPages: UInt64
    public let freeWanted: UInt64
    public let pageFreeTargetPages: UInt64
    public let fileCacheMinPages: UInt64

    /// Swap values in KB.
    public let swapTotalKB: UInt64
    public let swapUsedKB: UInt64
    public let swapFreeKB: UInt64

    /// Kernel memory-pressure state.
    public let pressureLevel: MemoryPressureLevel

    /// Free-memory level from `kern.memorystatus_level` (`0...100`), if
    /// available. This is the same value reported by `memory_pressure` as
    /// "System-wide memory free percentage".
    public let pressureFreePercent: Int?

    // MARK: - Derived values

    private var pkb: UInt64 { pageSize / 1024 }

    public var totalKB: UInt64 { totalBytes / 1024 }
    public var usableKB: UInt64 { usableBytes / 1024 }
    public var totalPages: UInt64 { pageSize > 0 ? totalBytes / pageSize : 0 }
    public var hardwareKB: UInt64 {
        usableBytes > 0 && totalBytes > usableBytes
            ? (totalBytes - usableBytes) / 1024
            : 0
    }

    public var freeKB: UInt64 { free * pkb }
    public var activeKB: UInt64 { active * pkb }
    public var inactiveKB: UInt64 { inactive * pkb }
    public var wiredKB: UInt64 { wired * pkb }
    public var speculativeKB: UInt64 { speculative * pkb }
    public var throttledKB: UInt64 { throttled * pkb }
    public var purgeableKB: UInt64 { purgeable * pkb }
    public var fileBackedKB: UInt64 { fileBacked * pkb }
    public var anonymousKB: UInt64 { anonymous * pkb }
    public var compStoredKB: UInt64 { compressorStored * pkb }
    public var compOccupiedKB: UInt64 { compressorOccupied * pkb }
    public var compInputKB: UInt64 { compressorInputBytes / 1024 }
    public var compOutputKB: UInt64 { compressorCompressedBytes / 1024 }
    public var compPoolKB: UInt64 { compressorPoolSizeBytes / 1024 }
    public var decompressedKB: UInt64 { decompressions * pkb }

    // Reclaim pipeline and cumulative I/O sizes (KB)
    public var pageableInternalKB: UInt64 { pageableInternalPages * pkb }
    public var reusablePagesKB: UInt64 { reusablePages * pkb }
    public var realtimeKB: UInt64 { realtimePages * pkb }
    public var sharedRegionKB: UInt64 { sharedRegionPages * pkb }
    public var cleanedKB: UInt64 { cleanedPages * pkb }
    public var pageFreeTargetKB: UInt64 { pageFreeTargetPages * pkb }
    public var fileCacheMinKB: UInt64 { fileCacheMinPages * pkb }
    public var pageInsKB: UInt64 { pageIns * pkb }
    public var pageOutsKB: UInt64 { pageOuts * pkb }
    public var swapInsKB: UInt64 { swapIns * pkb }
    public var swapOutsKB: UInt64 { swapOuts * pkb }
    public var reactivatedKB: UInt64 { reactivations * pkb }
    public var purgedKB: UInt64 { purges * pkb }

    // Logic layer
    public var kernelKB: UInt64 { wiredKB }
    public var compressedKB: UInt64 { compOccupiedKB }
    public var appKB: UInt64 { anonymousKB > purgeableKB ? anonymousKB - purgeableKB : 0 }
    public var cacheKB: UInt64 { fileBackedKB }
    public var availableKB: UInt64 { freeKB + throttledKB }
    public var reusableKB: UInt64 { purgeableKB + cacheKB + availableKB }
    public var usedKB: UInt64 { totalKB > reusableKB ? totalKB - reusableKB : 0 }

    // Compression
    public var compSavedKB: UInt64 {
        compStoredKB > compOccupiedKB ? compStoredKB - compOccupiedKB : 0
    }
    public var compRatio: Int {
        compStoredKB > 0 ? Int(compOccupiedKB * 100 / compStoredKB) : 0
    }
    /// Accumulated compressor ratio from the byte-level `vm.compressor_*`
    /// counters. Lower means the compressor stores data more efficiently.
    public var compAccRatio: Int {
        compInputKB > 0 ? Int(compOutputKB * 100 / compInputKB) : 0
    }

    // Presentation helpers
    public var usedPercent: Double {
        totalKB > 0 ? Double(usedKB) / Double(totalKB) * 100 : 0
    }
    public var swapUsedPercent: Double {
        swapTotalKB > 0 ? Double(swapUsedKB) / Double(swapTotalKB) * 100 : 0
    }

    /// Memory pressure as a percentage (`100 - free level`), matching the
    /// value Activity Monitor's Memory Pressure graph plots. `nil` when the
    /// kernel does not expose `kern.memorystatus_level`.
    public var pressurePercent: Double? {
        guard let free = pressureFreePercent else { return nil }
        return Double(min(max(100 - free, 0), 100))
    }

    // MARK: - Collection

    /// Collects a point-in-time snapshot from Mach and sysctl.
    public static func collect() -> MemoryInfo {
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
        guard kr == KERN_SUCCESS else {
            fatalError("host_statistics64 failed: \(kr)")
        }

        var pageSizeValue: vm_size_t = 0
        let pageSizeKR = host_page_size(hostPort, &pageSizeValue)
        guard pageSizeKR == KERN_SUCCESS else {
            fatalError("host_page_size failed: \(pageSizeKR)")
        }
        let pageSize = UInt64(pageSizeValue)
        let totalBytes = UInt64(ProcessInfo.processInfo.physicalMemory)
        let usableBytes = sysctlUInt64("hw.memsize_usable")

        var xsu = xsw_usage()
        var xsuSize = MemoryLayout<xsw_usage>.size
        sysctlbyname("vm.swapusage", &xsu, &xsuSize, nil, 0)

        let rawPressure = Int(sysctlInt32("kern.memorystatus_vm_pressure_level") ?? 1)
        let freePercent = sysctlInt32("kern.memorystatus_level").map { Int($0) }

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
            zeroFilled: UInt64(vmStat.zero_fill_count),
            reactivations: UInt64(vmStat.reactivations),
            pageIns: UInt64(vmStat.pageins),
            pageOuts: UInt64(vmStat.pageouts),
            faults: UInt64(vmStat.faults),
            copyOnWrite: UInt64(vmStat.cow_faults),
            lookups: UInt64(vmStat.lookups),
            hits: UInt64(vmStat.hits),
            purges: UInt64(vmStat.purges),
            decompressions: UInt64(vmStat.decompressions),
            compressions: UInt64(vmStat.compressions),
            swapIns: UInt64(vmStat.swapins),
            swapOuts: UInt64(vmStat.swapouts),
            totalBytes: totalBytes,
            usableBytes: usableBytes,
            compressorInputBytes: sysctlUInt64("vm.compressor_input_bytes"),
            compressorCompressedBytes: sysctlUInt64("vm.compressor_compressed_bytes"),
            compressorPoolSizeBytes: sysctlUInt64("vm.compressor_pool_size"),
            pageableInternalPages: sysctlUInt64("vm.page_pageable_internal_count"),
            reusablePages: sysctlUInt64("vm.page_reusable_count"),
            realtimePages: sysctlUInt64("vm.page_realtime_count"),
            sharedRegionPages: sysctlUInt64("vm.page_shared_region_count"),
            cleanedPages: sysctlUInt64("vm.page_cleaned_count"),
            freeWanted: sysctlUInt64("vm.page_free_wanted"),
            pageFreeTargetPages: sysctlUInt64("vm.vm_page_free_target"),
            fileCacheMinPages: sysctlUInt64("vm.vm_page_filecache_min"),
            swapTotalKB: UInt64(xsu.xsu_total) / 1024,
            swapUsedKB: UInt64(xsu.xsu_used) / 1024,
            swapFreeKB: UInt64(xsu.xsu_avail) / 1024,
            pressureLevel: MemoryPressureLevel(kernelValue: rawPressure),
            pressureFreePercent: freePercent.flatMap { (0...100).contains($0) ? $0 : nil }
        )
    }

    private static func sysctlInt32(_ name: String) -> Int32? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        let result = sysctlbyname(name, &value, &size, nil, 0)
        guard result == 0, size == MemoryLayout<Int32>.size else { return nil }
        return value
    }

    private static func sysctlUInt64(_ name: String) -> UInt64 {
        var value: UInt64 = 0
        var size = MemoryLayout<UInt64>.size
        let result = sysctlbyname(name, &value, &size, nil, 0)
        return result == 0 ? value : 0
    }

    /// Formats a KB value using binary units.
    public static func humanReadable(_ kb: UInt64) -> String {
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
