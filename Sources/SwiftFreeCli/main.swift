import Foundation
import SwiftFreeCore

//─── Argument Parsing ──────────────────────────────────────
enum Format { case table, csv, tsv }

var format: Format = .table
var showHeader = true
var seconds = 0
var count = 0
var topN = 10
var grouping: ProcessGrouping = .auto
var filter: String?
var useRSS = false
var precise = false
var expert = false

func parseTopCount(_ value: String) -> Int? {
    if value == "all" { return Int.max }
    if let number = Int(value), number >= 0 { return number }
    return nil
}

func parseGrouping(_ value: String) -> ProcessGrouping? {
    switch value {
    case "auto": return .auto
    case "cmd": return .cmd
    case "none": return ProcessGrouping.none
    default: return nil
    }
}

var args = Array(CommandLine.arguments.dropFirst())

// `SwiftFreeCli top [N|all]` is an alias for the default table plus --top.
if args.first == "top" {
    args.removeFirst()
    if let first = args.first, !first.hasPrefix("-"), let value = parseTopCount(first) {
        topN = value
        args.removeFirst()
    }
}

var i = 0
while i < args.count {
    switch args[i] {
    case "--csv":
        format = .csv
        i += 1
    case "--tsv":
        format = .tsv
        i += 1
    case "--no-header":
        showHeader = false
        i += 1
    case "-s", "--seconds":
        i += 1
        guard i < args.count, let n = Int(args[i]), n > 0 else {
            fputs("Error: -s requires a positive integer\n", stderr)
            exit(1)
        }
        seconds = n
        i += 1
    case "-c", "--count":
        i += 1
        guard i < args.count, let n = Int(args[i]), n > 0 else {
            fputs("Error: -c requires a positive integer\n", stderr)
            exit(1)
        }
        count = n
        i += 1
    case "-n", "--top":
        i += 1
        guard i < args.count, let value = parseTopCount(args[i]) else {
            fputs("Error: --top requires a non-negative integer or 'all'\n", stderr)
            exit(1)
        }
        topN = value
        i += 1
    case "-g", "--group":
        i += 1
        guard i < args.count, let value = parseGrouping(args[i]) else {
            fputs("Error: --group requires auto, cmd, or none\n", stderr)
            exit(1)
        }
        grouping = value
        i += 1
    case "-f", "--filter":
        i += 1
        guard i < args.count else {
            fputs("Error: --filter requires a regular expression\n", stderr)
            exit(1)
        }
        filter = args[i]
        i += 1
    case "--rss":
        useRSS = true
        i += 1
    case "-p", "--precise":
        precise = true
        i += 1
    case "-e", "--expert":
        expert = true
        i += 1
    case "-h", "--help":
        print("Usage: SwiftFreeCli [--csv|--tsv] [--no-header] [-s N] [-c N]")
        print("       SwiftFreeCli top [N|all] [--group MODE] [--filter REGEX] [--rss] [--precise]")
        print("                [--top N|all] [--group auto|cmd|none] [--filter REGEX]")
        print("                [--rss] [--precise] [--expert]")
        print("  --csv           CSV output (flat, single line)")
        print("  --tsv           TSV output (flat, single line)")
        print("  --no-header     Suppress header in CSV/TSV")
        print("  -s, --seconds N Repeat every N seconds")
        print("  -c, --count N   Repeat N times then exit")
        print("  -n, --top N     Top N processes by memory (default 10, 0 hides, all shows every match)")
        print("  -g, --group M   Grouping: auto (app bundle), cmd (executable), none")
        print("  -f, --filter R  Keep processes whose command matches the regular expression")
        print("  --rss           Use RSS instead of phys_footprint")
        print("  -p, --precise   Deduplicate shared memory for multi-process groups via footprint")
        print("  -e, --expert    Show compressor, reclaim, disk, misc, and fault detail")
        exit(0)
    default:
        i += 1
    }
}

// Default -s 1 when -c is set without -s
if count > 0 && seconds == 0 {
    seconds = 1
}

if let filter {
    do {
        _ = try NSRegularExpression(pattern: filter)
    } catch {
        fputs("Error: --filter requires a valid regular expression\n", stderr)
        exit(1)
    }
}

// ─── Main Loop ─────────────────────────────────────────────
var iteration = 0
while true {
    if count > 0 && iteration >= count { break }

    let info = MemoryInfo.collect()
    let currentHeader = iteration == 0 ? showHeader : false

    switch format {
    case .csv: Formatter.printCSV(info, header: currentHeader)
    case .tsv: Formatter.printTSV(info, header: currentHeader)
    case .table:
        Formatter.printTable(info)
        if expert {
            Formatter.printExpert(info)
        }
        if topN > 0 {
            let snapshot = ProcessCollector.collect(
                top: topN,
                grouping: grouping,
                filter: filter,
                useRSS: useRSS,
                precise: precise
            )
            Formatter.printTop(snapshot)
        }
    }

    iteration += 1

    if seconds == 0 || (count > 0 && iteration >= count) { break }

    Thread.sleep(forTimeInterval: Double(seconds))
}
