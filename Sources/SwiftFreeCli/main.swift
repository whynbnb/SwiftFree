import Foundation
import SwiftFreeCore

//─── Argument Parsing ──────────────────────────────────────
enum Format { case table, csv, tsv }

var format: Format = .table
var showHeader = true
var seconds = 0
var count = 0

var args = Array(CommandLine.arguments.dropFirst())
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
    case "-h", "--help":
        print("Usage: SwiftFreeCli [--csv|--tsv] [--no-header] [-s N] [-c N]")
        print("  --csv           CSV output (flat, single line)")
        print("  --tsv           TSV output (flat, single line)")
        print("  --no-header     Suppress header in CSV/TSV")
        print("  -s, --seconds N Repeat every N seconds")
        print("  -c, --count N   Repeat N times then exit")
        exit(0)
    default:
        i += 1
    }
}

// Default -s 1 when -c is set without -s
if count > 0 && seconds == 0 {
    seconds = 1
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
    case .table: Formatter.printTable(info)
    }

    iteration += 1

    if seconds == 0 || (count > 0 && iteration >= count) { break }

    Thread.sleep(forTimeInterval: Double(seconds))
}
