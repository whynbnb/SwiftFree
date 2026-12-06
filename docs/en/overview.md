# Overview

SwiftFree is a macOS memory usage viewer. It presents the kernel's raw VM counters in a form that is easier to interpret, and it reports how much memory is genuinely reclaimable instead of treating all non-free pages as "used".

The project is a standalone extraction of the `x free` module from [`x-cmd`](https://github.com/x-cmd/x-cmd), reimplemented in three independent forms.

## Design goals

- **Explain reclaimability.** Separate non-reclaimable usage from purgeable memory, file cache, and truly free pages.
- **Keep semantics consistent.** The shell script, Swift CLI, and SwiftUI app use the same metric definitions and output structure.
- **Use native data sources.** The Swift implementations call Mach and sysctl directly. The shell version parses `sysctl` and `vm_stat`.
- **Support both humans and scripts.** Provide a colored table for terminals and flat CSV/TSV for tooling.
- **Rank the real consumers.** Show the top memory processes using `phys_footprint`, with app grouping and optional RSS/precise modes.
- **Share where it helps.** The Swift targets share the `SwiftFreeCore` library, while the shell script remains a standalone single file.

## Repository layout

| Path | Role |
|---|---|
| `Package.swift` | Root Swift package: core library, CLI, and app |
| `SwiftFree.xcodeproj/` | Xcode project for the app and CLI targets |
| `project.yml` | XcodeGen specification used to regenerate the project |
| `shell/free.sh` | Single-file shell implementation for macOS |
| `Sources/SwiftFreeCore/MemoryInfo.swift` | Shared Mach/sysctl collection and derived metrics |
| `Sources/SwiftFreeCore/ProcessUsage.swift` | Top-process collection, grouping, and `phys_footprint` lookup |
| `Sources/SwiftFreeCli/main.swift` | CLI argument parsing and repeat loop |
| `Sources/SwiftFreeCli/Formatter.swift` | CLI table, CSV, and TSV rendering |
| `Sources/SwiftFreeApp/ContentView.swift` | Sidebar/detail split view and dashboard UI |
| `Sources/SwiftFreeApp/MemoryIdentity.swift` | Identity groups used by the Detail picker and column highlighting |
| `Sources/SwiftFreeApp/MemoryPressure+App.swift` | Memory-pressure colours, menu-bar tint, and localized level titles |
| `Sources/SwiftFreeApp/StateExport.swift` | JSON export schema for the current memory and process snapshot |
| `Sources/SwiftFreeApp/MemoryViewModel.swift` | Timer-driven refresh, lock state, and process-list collection |
| `Sources/SwiftFreeApp/AppSettings.swift` | Persisted theme, language, display, process, menu-bar, and login preferences; UI strings |
| `Sources/SwiftFreeApp/StatusBarController.swift` | Menu bar readout, interval submenu, lock and refresh actions |
| `Sources/SwiftFreeApp/SettingsView.swift` | General, startup, display, process count, and menu bar settings |
| `Sources/SwiftFreeApp/LaunchAtLogin.swift` | `SMAppService` wrapper for the login-item toggle |
| `Sources/SwiftFreeApp/HelpView.swift` | Tabbed help window for the dashboard, memory model, processes, and diagnosis |
| `Sources/SwiftFreeApp/SwiftFreeApp.swift` | `@main` app entry point and scenes |
| `Sources/SwiftFreeApp/AboutView.swift` | About window and app menu integration |
| `Sources/SwiftFreeApp/Resources/Assets.xcassets` | Xcode app icon asset catalog |
| `Assets/AppIconSource.png` | Source image for the app icon |
| `Support/Info.plist` | App bundle metadata and bundle identifier |
| `scripts/build-app.sh` | Builds a `.app` bundle from the root package |
| `scripts/generate-icon.swift` | Regenerates the app icon asset catalog from the source image |
| `sample/free/` | Reference copy of the upstream `x free` module (ignored by git) |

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

The Swift CLI and SwiftUI app share the `SwiftFreeCore` library. The shell script keeps its own metric implementation so that it remains a single-file, dependency-light tool.

## Data flow

1. **Collect** page counters and byte values from Mach and sysctl.
2. **Normalize** pages to KB using the kernel page size.
3. **Derive** human-oriented metrics such as `hardware`, `app`, `cache`, `available`, `reusable`, and `used`.
4. **Render** the result as a table, CSV, TSV, or SwiftUI view; the table also ranks the top processes.
5. **Repeat** when requested: the CLI loops on `-s`/`-c`; the app refreshes on a timer, which the window or menu bar can pause and refresh manually.

## Three implementations at a glance

| | Shell | Swift CLI | SwiftUI app |
|---|---|---|---|
| Data source | `sysctl` + `vm_stat` text | Mach `host_statistics64` + sysctl | Same as Swift CLI |
| Build | None | `swift build` | `swift build` |
| Output | Table / CSV / TSV | Table / CSV / TSV | Interactive dashboard |
| Top processes | `phys_footprint` via optional Python, else RSS; `--precise` refinement | `phys_footprint` + grouping/filter | `phys_footprint` or RSS + grouping/precise |
| Repeat mode | `-s`, `-c` | `-s`, `-c` | Timer, 1–10 s |
| Color control | TTY + `NO_COLOR` | TTY + `NO_COLOR` | SwiftUI colors |
| Minimum macOS | Current macOS with standard tools | 15 | 15 |
| Dependencies | `sysctl`, `vm_stat`, `awk`, `sed`, `grep`, `tr`, `bc`; optional `python3`/`footprint` for process detail | None beyond system frameworks | None beyond system frameworks |

## Compatibility and scope

- **macOS only.** The standalone tools target Darwin; the upstream `sample/` also contains a Linux awk parser, but it is not wired into these implementations.
- **No Linux backend.** The Swift CLI and app are macOS-specific.
- **No historical storage.** Every output is a point-in-time snapshot; the app does not keep charts or history.
- **Sampling is not atomic.** `sysctl` and `vm_stat`/Mach calls happen at slightly different times, so totals may drift by a small amount between runs.

## Where to go next

- Understand the formulas in [Memory model](memory-model.md).
- Learn the command-line contract in [CLI reference](cli.md).
- Explore the desktop UI in [SwiftUI app](app.md).
- Build and troubleshoot with [Development](development.md).
