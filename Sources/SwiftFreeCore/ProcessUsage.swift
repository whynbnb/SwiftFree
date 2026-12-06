import Foundation
import Darwin

/// How `ProcessCollector` groups processes before ranking them.
public enum ProcessGrouping: String, CaseIterable, Identifiable, Sendable {
    /// Merge helper processes into their `.app` bundle when possible.
    case auto
    /// Group by executable path.
    case cmd
    /// Keep every process separate.
    case none

    public var id: String { rawValue }
}

/// One row in the top-memory-process list.
///
/// Grouped rows contain several PIDs and report the sum of their physical
/// footprints (or RSS in `--rss` mode). Ungrouped rows contain exactly one PID.
public struct ProcessUsage: Identifiable, Sendable {
    /// Stable identity for SwiftUI lists.
    public let key: String
    /// Short display name, such as `Safari` or `zsh`.
    public let name: String
    /// Full executable, app bundle, or command line, used for tooltips.
    public let command: String
    public let pids: [Int32]
    public let memoryKB: UInt64
    public let elapsed: String
    public let processCount: Int

    public var id: String { key }
}

/// A point-in-time result from `ProcessCollector`.
public struct ProcessSnapshot: Sendable {
    public let processes: [ProcessUsage]
    public let grouping: ProcessGrouping
    public let usesPhysicalFootprint: Bool
    public let precise: Bool
    public let updated: Date
}

/// Collects and ranks processes by memory usage.
///
/// macOS reports two useful per-process numbers:
///
/// - RSS from `ps`: resident pages, which double-count shared memory.
/// - `phys_footprint` from `proc_pid_rusage`: the number Activity Monitor and
///   `footprint` use, which is a better measure of physical memory pressure.
///
/// The default follows upstream `x free`: use `phys_footprint`, fall back to
/// RSS when a process cannot be inspected, and optionally aggregate per app.
public enum ProcessCollector {
    private struct Item {
        let pid: Int32
        let elapsed: String
        let rssKB: UInt64
        let command: String
        let memoryKB: UInt64
    }

    private struct Group {
        var key: String
        var name: String
        var command: String
        var pids: [Int32]
        var memoryKB: UInt64
        var elapsed: String
        var processCount: Int
    }

    /// Returns the top `top` groups/processes by memory.
    ///
    /// - Parameters:
    ///   - top: Maximum number of rows. `0` returns an empty snapshot;
    ///     a very large number returns every match.
    ///   - grouping: `.auto`, `.cmd`, or `.none`.
    ///   - filter: Optional regular expression matched against the command line.
    ///   - useRSS: Use `ps` RSS instead of `phys_footprint`.
    ///   - precise: For multi-process groups, call `footprint` to deduplicate
    ///     shared memory across processes. Slower, but more accurate.
    public static func collect(
        top: Int,
        grouping: ProcessGrouping,
        filter: String? = nil,
        useRSS: Bool = false,
        precise: Bool = false
    ) -> ProcessSnapshot {
        let updated = Date()
        guard top > 0 else {
            return ProcessSnapshot(
                processes: [],
                grouping: grouping,
                usesPhysicalFootprint: !useRSS,
                precise: precise,
                updated: updated
            )
        }

        var items = readProcesses()
        if let filter, !filter.isEmpty {
            items = items.filter {
                $0.command.range(of: filter, options: .regularExpression) != nil
            }
        }

        let footprints = useRSS ? [:] : physicalFootprints(for: items.map(\.pid))
        let measured = items.map { item in
            Item(
                pid: item.pid,
                elapsed: item.elapsed,
                rssKB: item.rssKB,
                command: item.command,
                memoryKB: useRSS ? item.rssKB : (footprints[item.pid] ?? item.rssKB)
            )
        }

        let processes: [ProcessUsage]
        let effectivePrecise = precise && !useRSS
        if grouping == .none {
            processes = measured
                .sorted(by: byMemory)
                .prefix(top)
                .map { item in
                    ProcessUsage(
                        key: "pid:\(item.pid)",
                        name: shortName(for: item.command),
                        command: item.command,
                        pids: [item.pid],
                        memoryKB: item.memoryKB,
                        elapsed: item.elapsed,
                        processCount: 1
                    )
                }
        } else {
            processes = grouped(
                measured,
                grouping: grouping,
                top: top,
                precise: effectivePrecise
            )
        }

        return ProcessSnapshot(
            processes: processes,
            grouping: grouping,
            usesPhysicalFootprint: !useRSS,
            precise: effectivePrecise,
            updated: updated
        )
    }

    // MARK: - Grouping

    private static func grouped(
        _ items: [Item],
        grouping: ProcessGrouping,
        top: Int,
        precise: Bool
    ) -> [ProcessUsage] {
        var groups: [String: Group] = [:]
        groups.reserveCapacity(items.count)

        for item in items {
            let info = groupInfo(for: item.command, grouping: grouping)
            if var group = groups[info.key] {
                group.memoryKB += item.memoryKB
                group.processCount += 1
                group.pids.append(item.pid)
                if elapsedSeconds(item.elapsed) > elapsedSeconds(group.elapsed) {
                    group.elapsed = item.elapsed
                }
                groups[info.key] = group
            } else {
                groups[info.key] = Group(
                    key: info.key,
                    name: info.name,
                    command: info.command,
                    pids: [item.pid],
                    memoryKB: item.memoryKB,
                    elapsed: item.elapsed,
                    processCount: 1
                )
            }
        }

        var ranked = groups.values.sorted(by: byMemory)
        guard !ranked.isEmpty else { return [] }

        if precise {
            // `footprint` is relatively expensive. Only refine the rows that
            // could still enter the visible list after correction.
            let candidateCount = top >= ranked.count / 2
                ? ranked.count
                : max(top, 1) * 2
            let limit = min(ranked.count, candidateCount)
            for index in 0..<limit where ranked[index].processCount > 1 {
                if let footprint = footprintSummary(for: ranked[index].pids) {
                    ranked[index].memoryKB = footprint
                }
            }
            ranked.sort(by: byMemory)
        }

        return ranked.prefix(top).map { group in
            ProcessUsage(
                key: group.key,
                name: group.name,
                command: group.command,
                pids: group.pids,
                memoryKB: group.memoryKB,
                elapsed: group.elapsed,
                processCount: group.processCount
            )
        }
    }

    private static func byMemory(_ lhs: Item, _ rhs: Item) -> Bool {
        if lhs.memoryKB != rhs.memoryKB { return lhs.memoryKB > rhs.memoryKB }
        return lhs.pid < rhs.pid
    }

    private static func byMemory(_ lhs: Group, _ rhs: Group) -> Bool {
        if lhs.memoryKB != rhs.memoryKB { return lhs.memoryKB > rhs.memoryKB }
        return lhs.command.localizedStandardCompare(rhs.command) == .orderedAscending
    }

    private static func groupInfo(
        for command: String,
        grouping: ProcessGrouping
    ) -> (key: String, name: String, command: String) {
        let executable = executablePath(from: command)

        if grouping == .auto, let app = appBundlePath(from: command) {
            let bundleName = (app as NSString).lastPathComponent
            let name = bundleName.hasSuffix(".app")
                ? String(bundleName.dropLast(4))
                : bundleName
            return ("app:\(app)", name, app)
        }

        let executableName = (executable as NSString).lastPathComponent
        let name = executableName.hasSuffix(".app")
            ? String(executableName.dropLast(4))
            : executableName
        return ("exe:\(executable)", name, executable)
    }

    /// Mirrors upstream `get_exe_path`: an executable inside an app bundle is
    /// collapsed to the bundle path; otherwise take the first token.
    private static func executablePath(from command: String) -> String {
        if let range = command.range(of: ".app/") {
            return String(command[..<range.lowerBound]) + ".app"
        }
        return command.split(separator: " ", maxSplits: 1).first.map(String.init) ?? command
    }

    private static func appBundlePath(from command: String) -> String? {
        guard command.hasPrefix("/Applications/")
            || command.hasPrefix("/System/Applications/")
        else { return nil }
        guard let range = command.range(of: ".app/") else { return nil }
        return String(command[..<range.lowerBound]) + ".app"
    }

    private static func shortName(for command: String) -> String {
        let executable = executablePath(from: command)
        let name = (executable as NSString).lastPathComponent
        return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }

    private static func elapsedSeconds(_ value: String) -> Int {
        var text = value
        var total = 0

        if let dash = text.firstIndex(of: "-"),
           let days = Int(text[..<dash]) {
            total += days * 86_400
            text = String(text[text.index(after: dash)...])
        }

        let parts = text.split(separator: ":").compactMap { Int($0) }
        switch parts.count {
        case 3:
            total += parts[0] * 3_600 + parts[1] * 60 + parts[2]
        case 2:
            total += parts[0] * 60 + parts[1]
        case 1:
            total += parts[0]
        default:
            break
        }
        return total
    }

    // MARK: - Collection

    private static func readProcesses() -> [Item] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/ps")
        process.arguments = ["-ax", "-o", "pid=,etime=,rss=,command="]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return []
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0,
              let text = String(data: data, encoding: .utf8)
        else { return [] }

        var result: [Item] = []
        result.reserveCapacity(512)

        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let parts = trimmed.split(
                separator: " ",
                maxSplits: 3,
                omittingEmptySubsequences: true
            )
            guard parts.count == 4,
                  let pid = Int32(parts[0]),
                  let rssKB = UInt64(parts[2])
            else { continue }

            let command = String(parts[3])
            guard !command.isEmpty else { continue }

            result.append(
                Item(
                    pid: pid,
                    elapsed: String(parts[1]),
                    rssKB: rssKB,
                    command: command,
                    memoryKB: rssKB
                )
            )
        }
        return result
    }

    private static func physicalFootprints(for pids: [Int32]) -> [Int32: UInt64] {
        var result: [Int32: UInt64] = [:]
        result.reserveCapacity(pids.count)

        for pid in pids {
            var info = rusage_info_v4()
            let status = withUnsafeMutablePointer(to: &info) { pointer in
                pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                    proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
                }
            }
            if status == 0, info.ri_phys_footprint > 0 {
                result[pid] = info.ri_phys_footprint / 1024
            }
        }
        return result
    }

    private static func footprintSummary(for pids: [Int32]) -> UInt64? {
        guard !pids.isEmpty,
              FileManager.default.isExecutableFile(atPath: "/usr/bin/footprint")
        else { return nil }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/footprint")
        process.arguments = ["--noCategories"] + pids.map(String.init)

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return nil
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard let text = String(data: data, encoding: .utf8) else { return nil }

        for line in text.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("Summary Footprint:") else { continue }
            let value = trimmed.dropFirst("Summary Footprint:".count)
            return parseFootprintValue(String(value))
        }
        return nil
    }

    private static func parseFootprintValue(_ value: String) -> UInt64? {
        let parts = value.split(separator: " ", omittingEmptySubsequences: true)
        guard let first = parts.first, let number = Double(first) else { return nil }

        let unit = parts.count > 1 ? String(parts[1]).uppercased() : "KB"
        let multiplier: Double
        switch unit {
        case "GB": multiplier = 1_048_576
        case "MB": multiplier = 1_024
        default: multiplier = 1
        }
        return UInt64(number * multiplier)
    }
}
