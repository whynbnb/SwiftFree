# SwiftUI App

The SwiftUI app, `SwiftFree`, provides a live memory dashboard built on the same metric model as the CLI.

## 1. Requirements

- macOS 15 or later
- Swift 6.0+ / Xcode 16+ command line tools
- No third-party dependencies

Both the Swift package and the Xcode project target macOS 15 and build in Swift 6 language mode.

## 2. Run from source

```sh
swift build --product SwiftFreeApp
.build/debug/SwiftFreeApp
```

Or run it directly through SwiftPM:

```sh
swift run SwiftFreeApp
```

For the Xcode workflow:

```sh
open SwiftFree.xcodeproj
```

Select the `SwiftFree` scheme and run.

## 3. Build an app bundle

```sh
./scripts/build-app.sh
open build/SwiftFree.app
```

The script:

1. Runs `swift build -c release --product SwiftFreeApp`.
2. Creates `build/` and removes any existing `build/SwiftFree.app`.
3. Creates `Contents/MacOS` and `Contents/Resources`.
4. Copies the release binary to `Contents/MacOS/SwiftFree`.
5. Copies `Support/Info.plist`.
6. Generates `Contents/Resources/AppIcon.icns` from the asset catalog and writes `PkgInfo`.

The bundle is not code-signed or notarized. It is intended for local use; distributing it may require signing and a Gatekeeper review.

## 4. Source layout

| File | Responsibility |
|---|---|
| `Sources/SwiftFreeApp/SwiftFreeApp.swift` | `@main` entry point, shared monitor/settings, window scenes, app menu commands |
| `Sources/SwiftFreeApp/AppSettings.swift` | Persisted theme, language, menu-bar visibility and metric; UI strings |
| `Sources/SwiftFreeApp/StatusBarController.swift` | Menu bar status item, interval submenu, lock and refresh actions, Activity Monitor shortcut |
| `Sources/SwiftFreeApp/MemoryPressure+App.swift` | Memory-pressure colours, menu bar tint, and localized level titles |
| `Sources/SwiftFreeApp/StateExport.swift` | JSON export schema for the current memory and process snapshot |
| `Sources/SwiftFreeApp/ContentView.swift` | Sidebar/detail split view and dashboard sections |
| `Sources/SwiftFreeApp/MemoryIdentity.swift` | Identity groups used by the Detail picker and column highlighting |
| `Sources/SwiftFreeApp/MemoryViewModel.swift` | Timer-driven refresh, lock state, process-list collection, and published snapshot |
| `Sources/SwiftFreeApp/SettingsView.swift` | Settings window: appearance, language, display switches, process count, menu bar, login item |
| `Sources/SwiftFreeApp/LaunchAtLogin.swift` | `SMAppService` wrapper for the login-item toggle and its system status |
| `Sources/SwiftFreeApp/AboutView.swift` | About window: icon, version, link, MIT notice |
| `Sources/SwiftFreeApp/HelpView.swift` | Help window: tabbed guide to the dashboard, memory model, process metrics, and diagnosis |
| `Sources/SwiftFreeCore/MemoryInfo.swift` | Shared Mach/sysctl collection and derived metrics |
| `Sources/SwiftFreeCore/ProcessUsage.swift` | Top-process collection, grouping, and `phys_footprint` lookup |

The app imports `SwiftFreeCore`; it does not carry a second copy of the metric model.

## 5. Refresh lifecycle

```text
AppDelegate.applicationDidFinishLaunching
    → MemoryViewModel.startMonitoring()
        → refresh() immediately
        → Timer.scheduledTimer(every interval)
            → refresh() on the main actor

Lock
    → timer.invalidate()
    → last snapshot stays on screen

Unlock
    → refresh()
    → timer restarts with the selected interval
```

Details:

- The app delegate owns one `MemoryViewModel`; the window and the menu bar item observe the same snapshot for the whole process lifetime.
- The default interval is **2 seconds**.
- The menu bar submenu and the header timer menu offer **1, 2, 5, and 10 seconds**.
- Changing the interval restarts the timer through `updateInterval(_:)` when monitoring is active and unlocked.
- “Refresh Now” calls `refresh()` directly, even while locked.
- Locking pauses automatic refresh without clearing the current values.
- Theme, language, menu bar visibility, and the menu bar metric are persisted in `UserDefaults`.
- The selected interval and lock state are not persisted across launches.
- `MemoryViewModel` is marked `@MainActor`; memory collection runs on the main actor.
- The top-process list is collected only while the Processes page is visible. `setProcessCollection(_:)` starts and stops a background task, and a generation counter discards stale results when the page is left or the grouping changes.

## 6. UI structure

The main window uses a two-column `NavigationSplitView` with a minimum size of `720 × 520` and content-size-based window resizability.

- **Sidebar** — section list with `Overview`, `Processes`, `Details`, and `vm_stat`; the `vm_stat` entry can be hidden in Settings.
- **Detail** — a vertical `ScrollView` with the dashboard sections below.

The window uses the standard macOS split-view look: the sidebar has a native translucent material, while the detail pane uses the opaque `controlBackgroundColor`. Summary cards use `.ultraThinMaterial` with a subtle border.

### Memory Overview

- Three summary cards: `Total`, `Used`, `Reusable`.
- The info icon next to the heading maps Activity Monitor's memory panel to SwiftFree: Physical Memory → Total, Memory Used ≈ Used, Cached Files ≈ cache, Swap Used → Swap Used. Hovering a card or Detail value shows the same hints.
- A usage bar based on `usedPercent`, with ticks and labels at `50%` and `80%`, `0` at the start, and the total memory at the end.
- Three swap cards: `Swap Total`, `Swap Used`, `Swap Free`.
- A swap bar based on `swapUsedPercent`, with the same `50%` / `80%` ticks and the total swap at the end.
- A **Memory Pressure** card: the kernel level badge (`Normal` / `Warning` / `Critical`), the pressure percentage (`100 - kern.memorystatus_level`), and a coloured bar with ticks at `50%` and `66%`. The info button explains the concept and the two sysctls; the bar fill and badge follow the kernel level (green / amber / red).

### Detail (Logic Layer)

A grid showing:

```text
hardware  wired  compressed  app  purgeable  cache  available
```

Non-reclaimable values use red tones; reclaimable values use green.

The segmented control next to the heading switches the identity between `Total`, `Used`, `Reusable`, and `Available`. The equation strip shows the current value and its terms, while the grid highlights the matching columns and dims the rest. Selecting `Available` also highlights `free` and `throt` in the vm_stat summary. Clicking the `Total`, `Used`, or `Reusable` card above, or any value in the grid, selects the same identities; clicking a grid value again returns to `Total`. `≈` means the counters are sampled at slightly different moments.

### Processes

The `Processes` page shows the top memory consumers (15 by default, adjustable in Settings), matching the upstream `x free --top` view:

- Memory is `phys_footprint` from `proc_pid_rusage`, the same measure Activity Monitor uses. It includes compressed and swapped-out dirty pages, so it can be much larger than RSS. A remembered **phys_footprint / RSS** switch ranks by `ps` RSS instead.
- A remembered **Precise** switch calls `/usr/bin/footprint` for multi-process groups, removing duplicated shared memory. It is slower and is disabled while RSS mode is active.
- The info icon next to the heading holds the short footprint/grouping hint, while the snapshot timestamp stays visible.
- Grouping defaults to **App**: helper processes inside an `.app` bundle are merged, so an app appears once with a process count. The segmented control also offers **Command** (group by executable path) and **Process** (one row per PID).
- Columns are rank, `MEM`, share of physical memory, process count, elapsed time, and process name.
- Hovering a row shows the full command line and the PIDs it represents.
- Collection only runs while this page is visible, so leaving the page stops `ps` and `proc_pid_rusage` work.

### Details page

The `Details` entry sits directly below `Processes` and shows the same grouped counters as the CLI's `free -e` in one scrolling page:

- **Mem / Swap** — a CLI-style table with `total`, `used`, and `reusable` columns across `Mem:` and `Swap:` rows; the Mem row notes `(=purgeable + cache + available)`.
- **Detail (logic layer)** — `hardware`, `wired`, `compressed`, `app`, `purgeable`, `cache`, `available`.
- **vm_stat (physical layer)** — `hardware`, `wired`, `compressed`, `active`, `inactive`, `spec`, `free`, `throt`.
- **Memory compression** — `compressed`, `original`, `ratio`, `saved`.
- **Compressor (sysctl)** — `acc-out`, `acc-in`, `acc-ratio`, `decompress`, `pool-limit`.
- **Disk and swap I/O** — `page-in`, `page-out`, `swap-in`, `swap-out`.
- **Reclaim pipeline (sysctl)** — `pageable-I`, `reusable`, `cleaned`, `cache-min`, `free-target`, `free-want`.
- **Miscellaneous counters** — `shared-reg`, `realtime`, `reactiv`, `purged`.
- **Faults** — `tfault`, `cow`, `zero-fill`, shown as event counts.

The page deliberately omits explanatory captions; hover a value for its tooltip. Byte sizes are current, while compressor, disk, reclaim, reactivation, purge, and fault counters are cumulative since boot.

### vm_stat summary

The Overview dashboard shows a compact physical-layer grid:

```text
hardware  wired  compressed  active  inactive  spec  free  throt
```

Its heading has a **View all** link that opens the full `vm_stat` page.

### vm_stat page

The sidebar's `vm_stat` entry opens a dedicated page with the raw `vm_statistics64` counters:

- **Pages** — `free`, `active`, `inactive`, `speculative`, `throttled`, `wired down`, `purgeable`, `file-backed`, `anonymous`, `stored in compressor`, `occupied by compressor`. Each row shows the page count, its human-readable size, and its share of total physical pages. Counters overlap, so the shares do not add up to 100%; `stored in compressor` has no share because it is an original-data size rather than a physical page count.
- **Compressor (sysctl)** — `acc-in`, `acc-out`, `acc-ratio`, `pool-limit`, and `decompressed`, sourced from `vm.compressor_*` and `vm_statistics64`.
- **Reclaim pipeline (sysctl)** — `pageable internal`, `reusable pages`, `cleaned`, `cache minimum`, `free target`, `free wanted`, `shared region`, and `realtime`, sourced from `vm.page_*` and `vm.vm_page_*`.
- **Cumulative I/O and page lifecycle** — `page-in`, `page-out`, `swap-in`, `swap-out`, `reactivated`, and `purged`, shown as cumulative sizes since boot.
- **Events since boot** — `translation faults`, `copy-on-write`, `zero filled`, `reactivated`, `purged`, `compressions`, `decompressions`, `pageins`, `pageouts`, `swapins`, `swapouts`.
- **Object cache** — `object lookups`, `object hits`. These are provided by `vm_statistics64` but not printed by the `vm_stat` command.

Hover any row to see a short description of the counter. The header shows the kernel page size, the total number of physical pages, and the total memory size. It also shows the timestamp of the current snapshot, and a **Locked** badge appears when automatic refresh is paused.

### Memory compression

The compression metrics sit directly below the vm_stat summary and share its middle columns, so `compressed`, `original`, `ratio`, and `saved` line up under `compressed`, `active`, `inactive`, and `spec`. There is no divider between the two rows; values use the same secondary text color, with `saved` highlighted in green.

### Toolbar and menu bar

The refresh interval is available in two places:

**Menu bar status item**

- The menu bar item follows the **Menu bar shows** setting: **Memory usage** (memory-chip icon, used percentage) or **Memory pressure** (gauge icon, pressure percentage).
- In **Memory usage** mode the number and tint both describe usage: green up to 50%, orange 50–80%, red above 80%.
- In **Memory pressure** mode they both follow the kernel level: green normal, amber warning, red critical. The tooltip names the level and, when available, the pressure percentage.
- The dropdown summary matches the selected metric, so the number, colour, and summary never mix usage and pressure.
- Clicking it opens a menu with the selected metric's live summary.
- **Refresh Interval** is a submenu with `1 second`, `2 seconds`, `5 seconds`, and `10 seconds`; the active value has a checkmark.
- The same menu provides **Refresh Now**, **Lock Updates**, **Open Main Window**, **Activity Monitor**, **Settings…**, **About**, **Restart**, and **Quit**. **Activity Monitor** opens the system's `/System/Applications/Utilities/Activity Monitor.app` for comparison with SwiftFree's readings.
- The status menu keeps labels short: app-name repetition is avoided, and **Quit** has no keyboard shortcut in this menu.

**Window header**

- A compact timer menu shows the active interval, for example `2s`.
- Opening it lists `1 second`, `2 seconds`, `5 seconds`, and `10 seconds` with a checkmark on the active value.
- This keeps the interval reachable even when the menu bar item is hidden by a menu bar manager.

The window toolbar also contains:

- **Lock** — pauses the automatic refresh timer and shows a `Locked` badge next to the overview heading. Use it to freeze the current values.
- **Refresh Now** — collects a fresh snapshot immediately.
- **More** (ellipsis) — the rightmost menu:
  - **Export Current State…** writes pretty-printed JSON named `SwiftFree-YYYY-MM-DD-HHmmss.json`. It contains the displayed summary, the full `MemoryInfo` snapshot, the pressure state, and the currently collected top-process rows.
  - **Save Screenshot…** saves the main window, including the toolbar, as `SwiftFree-YYYY-MM-DD-HHmmss.png`.
  - **Copy Summary** copies a short text snapshot with totals, swap, pressure, and the first five processes.
  - **Help** opens the Help window: four tabs cover quick start, the memory model, process metrics, and diagnosis. The guide is written for macOS and links to the x-cmd free project for reference.

### About window

The app menu's **About SwiftFree** item opens a dedicated window containing:

- the app icon
- the app name and version (`1.1`)
- a one-sentence feature description
- the GitHub link `https://github.com/whynbnb/SwiftFree`
- the MIT open-source notice

### Help window

The toolbar's **More > Help** entry opens a fixed-size help window with four tabs:

- **Quick Start** — read the screen in three steps, everyday actions, and the colour scales.
- **Memory Model** — Detail fields, compression and swap, the identities behind them, the vm_stat page states, and the red/green colour rules.
- **Processes** — `phys_footprint` versus RSS, grouping, precise deduplication, and table columns.
- **Diagnose** — memory-pressure levels and what to do for common signals, including why memory cleaners are unnecessary.

The guide focuses on macOS and uses no external images. Its footer links to `https://free.x-cmd.com` as a reference.

### Settings window

Open it from **SwiftFree > Settings…** (`⌘,`) or the menu bar item's **Settings…** entry.

- **General** — the theme (`System`, `Light`, `Dark`) is applied to the whole app through `NSApp.appearance`; the language (`System`, `中文`, `English`) updates the dashboard, About window, status menu, and Settings immediately. Technical metric names such as `wired`, `compressed`, and `purgeable` intentionally remain in English to match the CLI and system counters.
- **Startup** — `Open at login` registers the app through `SMAppService`. The toggle reads the live system status, so changes made in **System Settings > General > Login Items** appear when the Settings window becomes active. If macOS reports `requiresApproval`, the toggle opens the Login Items pane instead of registering again. Keep the app in `/Applications`; a login item registered from `build/` points at that temporary path.
- **Processes** — `Top processes` adjusts how many rows the Processes page collects, from 1 to 200. The default is 15; the reset button returns to it.
- **Display** — `Show memory and swap bars`, `Show memory pressure`, and `Show vm_stat`; all three are on by default. Hiding vm_stat removes both the sidebar entry and the Overview vm_stat/compression summary. Hiding the bars removes the memory and swap bars, while hiding the pressure card removes the card; the menu bar is unaffected.
- **Menu Bar** — toggles the status item and chooses `Memory usage` or `Memory pressure`. The icon, number, colour, tooltip, and dropdown summary all follow that metric. When the item is off, SwiftFree removes its `NSStatusItem`, no longer occupies the menu bar, and quits after the last window closes.

Theme, language, display visibility, menu bar visibility, and the menu bar metric persist across launches. The Processes page's RSS, Precise, and row-count preferences are persisted as `settings.processUseRSS`, `settings.processPrecise`, and `settings.processTopCount`; the display switches use `settings.showUsageBars`, `settings.showMemoryPressure`, and `settings.showVMStat`; the menu bar metric uses `settings.menuBarMetric`. The refresh interval and lock state do not.

## 7. Color rules

| Element | Rule |
|---|---|
| Used memory card and usage bar | Green ≤ 50%, yellow 50–80%, red > 80% |
| Swap Used card and swap bar | Same thresholds: green ≤ 50%, yellow 50–80%, red > 80% |
| Reclaimable values | Green |
| Non-reclaimable values | Red or dim red |
| Physical-layer values | Secondary, except free/throttled in green |
| Process memory | Green < 100 MiB, orange 100–500 MiB, purple 500 MiB–1 GiB, red ≥ 1 GiB |
| Menu bar in Memory usage mode | Green ≤ 50%, orange 50–80%, red > 80%, matching the usage bars |
| Memory pressure badge, bar, and menu bar in Memory pressure mode | Green (normal), amber (warning), red (critical), following `kern.memorystatus_vm_pressure_level` |

These thresholds are presentation-only; they do not change the underlying metrics.

## 8. Bundle metadata

The generated `Info.plist` contains:

| Key | Value |
|---|---|
| `CFBundleExecutable` | `SwiftFree` |
| `CFBundleIconFile` | `AppIcon` |
| `CFBundleIconName` | `AppIcon` |
| `CFBundleIdentifier` | `me.whynbnb.SwiftFree` |
| `CFBundleName` | `SwiftFree` |
| `CFBundleDisplayName` | `SwiftFree` |
| `CFBundleShortVersionString` | `1.1` |
| `CFBundleVersion` | `2` |
| `LSMinimumSystemVersion` | `15.0` |
| `NSPrincipalClass` | `NSApplication` |

The bundle identifier is owned by the app target and is also written into `Support/Info.plist`, so the SwiftPM bundle script and Xcode build produce the same identity.

## 9. Icon generation

```sh
swift scripts/generate-icon.swift
```

The source image is `Assets/AppIconSource.png`. The script:

1. Builds a 1024×1024 master on the standard macOS icon grid:
   - 100 px transparent margin
   - 824×824 rounded-square content area
   - 22.5% corner radius
2. Generates every Xcode-required size from 16×16 to 1024×1024.
3. Writes `Sources/SwiftFreeApp/Resources/Assets.xcassets/AppIcon.appiconset` with `Contents.json`.

Xcode compiles the asset catalog through `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon`. The SwiftPM bundle script (`scripts/build-app.sh`) converts the same asset catalog into `Contents/Resources/AppIcon.icns`.

The asset catalog and source image are tracked in git. There is no longer a root-level `AppIcon.icns` or generated iconset to maintain.

## 10. Current limitations

- No history or charts.
- No notifications.
- Theme, language, menu bar visibility, and the menu bar metric persist; the interval and lock state reset on launch.
- Third-party menu bar managers can hide the status item until it is allowed in their settings.
- Export covers the current JSON snapshot, a window screenshot, and a text summary; there is no CSV/TSV or time-series export.
- The Processes page has persisted RSS and Precise switches plus a configurable row count; `--filter` and `--top all` remain CLI-only.
- `MemoryInfo.collect()` calls `fatalError` if `host_statistics64` fails; there is no in-app recovery path.
- The app has no tests, sandbox entitlements, signing, or notarization configuration.

For the underlying metrics, see [Memory model](memory-model.md). For build troubleshooting, see [Development](development.md).
