# Development

This guide covers building, implementation details, verification, and troubleshooting.

## 1. Requirements

| Tool | Needed for |
|---|---|
| macOS | All implementations |
| `/bin/sh`, `sysctl`, `vm_stat`, `awk`, `sed`, `grep`, `tr`, `bc` | Shell version |
| Swift 6.0+ / Xcode 16+ command line tools | CLI and app |
| Xcode | App development through `SwiftFree.xcodeproj` |
| XcodeGen (optional) | Regenerating the Xcode project from `project.yml` |
| `iconutil` | Regenerating the app icon |

Platform minimums:

- Shell: any current macOS with the standard command-line tools.
- Swift CLI: macOS 15.
- Swift app: macOS 15.

Both Swift targets use Swift 6 language mode, so strict concurrency checking is enabled.

There are no third-party Swift packages.

## 2. Build and run

### Shell

```sh
chmod +x shell/free.sh
./shell/free.sh
```

### Swift package

```sh
swift build
```

This builds the `SwiftFreeCore` library, `SwiftFreeCli`, and `SwiftFreeApp` executables.

### Swift CLI

```sh
swift build -c release --product SwiftFreeCli
.build/release/SwiftFreeCli
```

### SwiftUI app

```sh
swift build --product SwiftFreeApp
.build/debug/SwiftFreeApp
```

Or:

```sh
swift run SwiftFreeApp
```

### App bundle

```sh
./scripts/build-app.sh
open build/SwiftFree.app
```

The bundle is written to `build/SwiftFree.app`; nothing is generated at the repository root.

### Xcode project

```sh
open SwiftFree.xcodeproj
```

Command-line build:

```sh
xcodebuild \
  -project SwiftFree.xcodeproj \
  -scheme SwiftFree \
  -configuration Debug \
  build
```

The `SwiftFree` scheme builds the app; `SwiftFreeCLI` builds the command-line tool. Both use the local `SwiftFreeCore` package product.

### App icon

```sh
swift scripts/generate-icon.swift
```

The script reads `Assets/AppIconSource.png` and regenerates the Xcode asset catalog at `Sources/SwiftFreeApp/Resources/Assets.xcassets/AppIcon.appiconset`. Xcode compiles the catalog directly; `scripts/build-app.sh` converts it to `Contents/Resources/AppIcon.icns` for the SwiftPM bundle.

## 3. Repository hygiene

`.gitignore` excludes:

- `.build/`
- `build/`
- `.swiftpm/`
- `*.o`, `*.d`
- `DerivedData/`
- `.DS_Store`
- `AppIcon.icns`
- `AppIcon.iconset/`
- `*.app/`
- `xcuserdata/`
- `sample/`

The checked-in source contains the root package, Swift sources, shell script, Xcode project, support files, scripts, and documentation. `SwiftFree.xcodeproj` is generated from `project.yml`; keep both in sync when changing targets or build settings.

## 4. Shell implementation

Key flow in `shell/free.sh`:

```text
parse args
  → setup_colors
  → loop
      → collect_memory
          → sysctl page size / total / usable
          → vm_stat page counters
          → swap fields
          → derived metrics
      → print_table / print_csv / print_tsv
      → print_expert when --expert is set
      → print_top for the table format
      → sleep if repeating
```

Implementation notes:

- `set -e` makes failures in core commands fatal.
- `parse_pages` uses `grep`, `awk '{print $NF}'`, and `tr -d '.'` to extract the last numeric token from `vm_stat` lines.
- The swap parser extracts `total = ...`, `used = ...`, and `free = ...` with a regular expression and converts `K/M/G/T` to KB.
- `print_top` sends a `ps` snapshot to awk. When `python3` exists, a small `ctypes` helper calls `proc_pid_rusage` and replaces RSS with `phys_footprint`; otherwise RSS is used.
- `--precise` invokes `/usr/bin/footprint --noCategories` for multi-process groups and parses `Summary Footprint`.
- Expert rows use the additional `vm.compressor_*`, `vm.page_*`, and `vm.vm_page_*` sysctls.
- Human-readable formatting uses `bc -l` for division.
- Color is enabled only when stdout is a TTY and `NO_COLOR` is empty.
- Table output is printed in full on every iteration; CSV/TSV headers are printed only on the first iteration.
- The parser expects English `vm_stat` labels.

## 5. Swift CLI implementation

| File | Responsibility |
|---|---|
| `Sources/SwiftFreeCore/MemoryInfo.swift` | Call `host_statistics64` and `sysctlbyname` (including the memory-pressure sysctls), expose shared derived metrics |
| `Sources/SwiftFreeCore/ProcessUsage.swift` | Collect `ps` rows, call `proc_pid_rusage`, group and rank processes |
| `Sources/SwiftFreeCli/main.swift` | Parse arguments, run the repeat loop, dispatch to formatter |
| `Sources/SwiftFreeCli/Formatter.swift` | Render table, CSV, and TSV |

Implementation notes:

- The core model lives in `SwiftFreeCore` and is imported by both the CLI and app.
- Page counters come from `vm_statistics64_data_t`.
- `pageSize` comes from `host_page_size`; the mutable `vm_kernel_page_size` global is not concurrency-safe in Swift 6.
- Total memory comes from `ProcessInfo.processInfo.physicalMemory`.
- `hw.memsize_usable`, `vm.swapusage`, `vm.compressor_*`, and `vm.page_*`/`vm.vm_page_*` are read with `sysctlbyname`.
- Page-shaped sysctl values are multiplied by the kernel page size; byte-shaped compressor values are divided by 1024.
- `ProcessCollector` runs `ps` for PID/etime/RSS/command, then `proc_pid_rusage(..., RUSAGE_INFO_V4, ...)` for `ri_phys_footprint`. `--precise` invokes `/usr/bin/footprint` for multi-process groups.
- A failed `host_statistics64` call triggers `fatalError`.
- Color is enabled only when stdout is a TTY and `NO_COLOR` is empty.
- `Thread.sleep(forTimeInterval:)` drives repeat mode.
- CSV/TSV use integer KB values and print the header once.

## 6. SwiftUI app implementation

- `SwiftFreeApp` is the `@main` entry point in `Sources/SwiftFreeApp/SwiftFreeApp.swift`.
- `AppDelegate` owns the single `MemoryViewModel` and the `StatusBarController`.
- The app delegate starts monitoring at launch; no view controls the timer lifecycle.
- `MemoryInfo.pressureLevel` comes from `kern.memorystatus_vm_pressure_level` (`1`/`2`/`4`); `pressurePercent` is `100 - kern.memorystatus_level`. The Overview renders both, and `MemoryPressure+App.swift` centralizes the colours and localized level names.
- `MemoryViewModel` is `@MainActor` and publishes `info`, `interval`, `isLocked`, `lastUpdated`, plus the process snapshot (`processes`, `processGroup`, `processUseRSS`, `processPrecise`, `processLimit`, `processesUpdated`, `isCollectingProcesses`).
- `startMonitoring()` refreshes immediately and schedules a repeating `Timer`.
- `setLocked(_:)` invalidates or restarts the timer; `refresh()` still works while locked.
- `updateInterval(_:)` changes the interval and restarts the timer when monitoring and unlocked.
- `setProcessCollection(_:)` starts a detached `ProcessCollector` task while the Processes page is visible and cancels it on leave. A generation counter prevents stale results from replacing newer ones.
- `updateProcessGroup(_:)` changes `auto`/`cmd`/`none` and triggers a fresh process collection.
- `updateProcessUseRSS(_:)` switches between `phys_footprint` and RSS and triggers a fresh collection; the choice is read from `settings.processUseRSS` when the page opens.
- `updateProcessPrecise(_:)` switches footprint deduplication and triggers a fresh collection; the choice is read from `settings.processPrecise`. Timer refreshes skip a new process collection while one is already running.
- `updateProcessLimit(_:)` clamps the requested row count to `1...200` and triggers a fresh collection; the value is read from `settings.processTopCount`.
- `StatusBarController` builds an `NSStatusItem` whose icon and percentage are drawn into one non-template image tinted by the kernel memory-pressure level (green/amber/red), plus an `NSMenu` containing the folded interval submenu, lock, refresh, Settings, About, Restart, and Quit actions.
- Restart uses `NSWorkspace.OpenConfiguration.createsNewApplicationInstance` and terminates the current process after the new instance launches.
- The Settings action selector is named `showPreferences`; macOS 26 otherwise attaches a gear image to a selector named `openSettings`.
- The window toolbar also exposes the interval as a compact timer menu, so it remains reachable when the status item is hidden.
- The toolbar's More menu exports a JSON snapshot through `StateExport`, saves a PNG of the window frame, and copies a plain-text summary; `MemoryInfo` conforms to `Codable` for the export.
- `AppSettings` persists `theme`, `language`, `menuBarEnabled`, `processUseRSS`, `processPrecise`, `processTopCount`, `showUsageBars`, `showMemoryPressure`, and `showVMStat` in `UserDefaults` under `settings.*` keys.
- `AppDelegate` applies the theme with `NSApp.appearance`, creates or removes the status item as `menuBarEnabled` changes, and returns `!menuBarEnabled` from `applicationShouldTerminateAfterLastWindowClosed`.
- Localization is a lightweight runtime layer: `AppSettings.text(_:zh:)` and `intervalTitle(_:)` select English or Chinese without `.strings` resources.
- `SettingsView` uses a grouped `Form` with Appearance, Interface, Display switches, Processes (top-row stepper), and Menu Bar sections; `AppCommands` replaces the standard About, Settings, and Quit entries and opens the corresponding `Window` scenes.
- `AppCommands` does not observe settings changes, so `AppDelegate.updateAppMenuTitles()` rewrites the About/Settings/Quit titles when the language changes.
- The app imports `SwiftFreeCore` and uses the same formulas as the CLI.
- The UI is a `NavigationSplitView` with a sidebar and a detail `ScrollView` containing the overview, processes, details, physical, and compression sections. The sidebar order is Overview, Processes, Details, then vm_stat, and it filters out `vm_stat` when `settings.showVMStat` is off; the Overview hides the usage bars, pressure card, and vm_stat summary independently.
- The Processes page renders a configurable top-N table with a segmented app/command/process grouping control; the Details page mirrors `free -e` as one compact set of labelled rows; the vm_stat page adds compressor, reclaim, cumulative-I/O, event, and object-cache tables.
- The sidebar keeps the native translucent material; the detail pane uses an opaque `controlBackgroundColor` background.

## 7. Implementation comparison

| Area | Shell | Swift CLI | SwiftUI app |
|---|---|---|---|
| Acquisition | Text parsing | Mach + sysctl | Mach + sysctl |
| Model location | Functions inside `free.sh` | `SwiftFreeCore` | `SwiftFreeCore` |
| Shared code | None | `SwiftFreeCore` | `SwiftFreeCore` |
| Human formatting | `bc` | Swift `String(format:)` | Swift `String(format:)` |
| CSV/TSV | Yes | Yes | No |
| Top processes | Optional Python + footprint fallback | `proc_pid_rusage` + footprint | `proc_pid_rusage` |
| Repeat mechanism | `sleep` loop | `Thread.sleep` loop | `Timer` |
| Color control | TTY + `NO_COLOR` | TTY + `NO_COLOR` | SwiftUI colors |
| Acquisition failure handling | Non-zero exit / failed parse | `fatalError` | `fatalError` |

The shell implementation intentionally remains a standalone single file. The Swift targets share `SwiftFreeCore` and are exposed through one root package and one Xcode project.

## 8. Manual verification

There are no automated tests or CI configuration. A basic parity check:

```sh
./shell/free.sh --csv --no-header
swift build -c release --product SwiftFreeCli
.build/release/SwiftFreeCli --csv --no-header
```

Compare the 21 fields. Small differences are expected because the two snapshots are taken at different times and because the shell and Swift paths sample via different APIs.

Also verify:

- `--tsv` produces tab-separated output.
- `-c 3` produces exactly three rows.
- `-c` without `-s` uses a one-second interval.
- The header appears only once in repeated CSV/TSV mode.
- `--top 3` produces three rows, `--top 0` hides the section, and `--top all --filter <term>` filters correctly.
- `--group auto`, `cmd`, and `none` produce different row counts as expected.
- `--expert` appends the `comp`, `disk`, `pageq`, `misc`, and `faults` rows.
- `NO_COLOR=1` disables colors in both implementations.
- Piping the Swift CLI disables colors.

## 9. Troubleshooting

### `free.sh: Permission denied`

```sh
chmod +x shell/free.sh
```

### Shell output contains no colors

Colors are disabled when stdout is not a TTY or when `NO_COLOR` is set. Test in a terminal or unset `NO_COLOR`.

### Swift CLI still has colors when redirected

It should not; color depends on `isatty` and `NO_COLOR`. If you need to force plain output, set `NO_COLOR=1` or redirect stdout to a file or pipe.

### `hardware` is 0

`hw.memsize_usable` is unavailable on that machine. This is a supported fallback, not an error.

### Swap values are 0

The machine may have no swap configured or no swap in use. `vm.swapusage` can also fail to populate values in unusual environments.

### `host_statistics64 failed`

The Mach call returned an error. This is rare on normal macOS systems. The CLI and app terminate rather than continuing with partial data.

### App build fails on an older macOS

The app requires macOS 15 and Swift 6. Upgrade the OS and Xcode toolchain, or change the deployment target and Swift language mode in both `Package.swift` and `project.yml` together.

### `build/SwiftFree.app` will not open

The bundle is unsigned. For local use, remove the quarantine attribute if needed:

```sh
xattr -dr com.apple.quarantine build/SwiftFree.app
```

For distribution, sign and notarize the app.

### The app icon is missing

Regenerate the Xcode asset catalog from the source image:

```sh
swift scripts/generate-icon.swift
```

Then rebuild the bundle or the Xcode app target.

### CSV consumers need total memory

The CSV schema intentionally omits `total` and `hardware`. Obtain total separately, for example with `sysctl -n hw.memsize`, or compute percentages in the consumer.

## 10. Known limitations and polish backlog

- No automated tests, CI, linting, or formatting configuration.
- No historical data or charting in the app; export is limited to the current JSON snapshot, a window screenshot, and a text summary.
- No code signing or notarization in the bundle script.
- Shell parser depends on English labels and `bc`.
- Xcode project settings are generated from `project.yml`; regenerate with `xcodegen generate` after changing targets.
- Versions are tagged manually; there is no automated release pipeline.

## 11. Origin and license

The project is extracted from the `x free` module in [`x-cmd/x-cmd`](https://github.com/x-cmd/x-cmd), then reimplemented as standalone tools. The local `sample/free/` directory contains a reference copy of the upstream module.

The repository root is licensed under the **MIT License**; see [LICENSE](../../LICENSE). Note that `sample/free/latest` carries an **AGPLv3** notice from upstream. If you redistribute the sample or derive from it, review the applicable license terms separately.

SwiftFree itself was vibe-coded with DeepSeek V4.1 Flash / OpenCode.
