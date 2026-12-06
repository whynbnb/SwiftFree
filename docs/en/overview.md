# Overview

SwiftFree is a macOS memory usage viewer. It presents the kernel's raw VM counters in a form that is easier to interpret, and it reports how much memory is genuinely reclaimable instead of treating all non-free pages as "used".

The project is a standalone extraction of the `x free` module from [`x-cmd`](https://github.com/x-cmd/x-cmd), reimplemented in three independent forms.

## Design goals

- **Explain reclaimability.** Separate non-reclaimable usage from purgeable memory, file cache, and truly free pages.
- **Keep semantics consistent.** The shell script, Swift CLI, and SwiftUI app use the same metric definitions and output structure.
- **Use native data sources.** The Swift implementations call Mach and sysctl directly. The shell version parses `sysctl` and `vm_stat`.
- **Support both humans and scripts.** Provide a colored table for terminals and flat CSV/TSV for tooling.
- **Stay standalone.** Each implementation can be built and used on its own; there is no shared runtime library.

## Repository layout

| Path | Role |
|---|---|
| `shell/free.sh` | Single-file shell implementation for macOS |
| `swift-cli/` | Native Swift command-line tool |
| `swift-cli/Sources/SwiftFreeCli/MemoryInfo.swift` | Mach/sysctl collection and derived metrics |
| `swift-cli/Sources/SwiftFreeCli/Formatter.swift` | Table, CSV, and TSV rendering |
| `swift-cli/Sources/SwiftFreeCli/main.swift` | Argument parsing and repeat loop |
| `swift-app/` | SwiftUI desktop application |
| `swift-app/Sources/SwiftFreeApp/ContentView.swift` | Dashboard UI |
| `swift-app/Sources/SwiftFreeApp/MemoryViewModel.swift` | Timer-driven refresh state |
| `swift-app/Sources/SwiftFreeApp/MemoryInfo.swift` | Shared-in-spirit metric model |
| `swift-app/scripts/build-app.sh` | Builds a `.app` bundle |
| `swift-app/scripts/generate-icon.swift` | Generates `AppIcon.icns` from an SF Symbol |
| `sample/free/` | Reference copy of the upstream `x free` module (not tracked in git) |

## Architecture

```text
                  ┌─ shell/free.sh ── sysctl + vm_stat text
macOS kernel ─────┤
                  ├─ SwiftFreeCli ─── host_statistics64 + sysctlbyname
                  └─ SwiftFree ────── same APIs, refreshed by a Timer
                                      │
                                      ▼
                              MemoryInfo metrics
                                      │
                ┌─────────────────────┼─────────────────────┐
                ▼                     ▼                     ▼
          three-layer table      CSV / TSV            SwiftUI dashboard
```

The three implementations do not share a package. They intentionally duplicate the small metric model so that each can remain a self-contained artifact.

## Data flow

1. **Collect** page counters and byte values from Mach and sysctl.
2. **Normalize** pages to KB using the kernel page size.
3. **Derive** human-oriented metrics such as `hardware`, `app`, `cache`, `available`, `reusable`, and `used`.
4. **Render** the result as a table, CSV, TSV, or SwiftUI view.
5. **Repeat** when requested: the CLI loops on `-s`/`-c`; the app refreshes on a timer.

## Three implementations at a glance

| | Shell | Swift CLI | SwiftUI app |
|---|---|---|---|
| Data source | `sysctl` + `vm_stat` text | Mach `host_statistics64` + sysctl | Same as Swift CLI |
| Build | None | `swift build` | `swift build` |
| Output | Table / CSV / TSV | Table / CSV / TSV | Interactive dashboard |
| Repeat mode | `-s`, `-c` | `-s`, `-c` | Timer, 1–10 s |
| Color control | TTY + `NO_COLOR` | TTY only | SwiftUI colors |
| Minimum macOS | Current macOS with standard tools | 13 | 14 |
| Dependencies | `sysctl`, `vm_stat`, `awk`, `sed`, `grep`, `tr`, `bc` | None beyond system frameworks | None beyond system frameworks |

## Compatibility and scope

- **macOS only.** The standalone tools target Darwin; the upstream `sample/` also contains a Linux awk parser, but it is not wired into these implementations.
- **No Linux backend.** `swift-cli` and `swift-app` are macOS-specific.
- **No historical storage.** Every output is a point-in-time snapshot; the app does not keep charts or history.
- **Sampling is not atomic.** `sysctl` and `vm_stat`/Mach calls happen at slightly different times, so totals may drift by a small amount between runs.

## Where to go next

- Understand the formulas in [Memory model](memory-model.md).
- Learn the command-line contract in [CLI reference](cli.md).
- Explore the desktop UI in [SwiftUI app](app.md).
- Build and troubleshoot with [Development](development.md).
