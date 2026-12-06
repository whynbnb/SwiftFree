# SwiftUI App

The SwiftUI app, `SwiftFree`, provides a live memory dashboard built on the same metric model as the CLI.

## 1. Requirements

- macOS 13 or later
- Swift 5.9+ / Xcode command line tools
- No third-party dependencies

Both the Swift package and the Xcode project target macOS 13.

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
| `Sources/SwiftFreeApp/SwiftFreeApp.swift` | `@main` entry point, window scenes, app menu command |
| `Sources/SwiftFreeApp/AboutView.swift` | About window: icon, version, link, MIT notice |
| `Sources/SwiftFreeApp/ContentView.swift` | Dashboard sections, controls, layout |
| `Sources/SwiftFreeApp/MemoryViewModel.swift` | Timer-driven refresh and published state |
| `Sources/SwiftFreeCore/MemoryInfo.swift` | Shared Mach/sysctl collection and derived metrics |

The app imports `SwiftFreeCore`; it does not carry a second copy of the metric model.

## 5. Refresh lifecycle

```text
ContentView.onAppear
    → MemoryViewModel.startMonitoring()
        → refresh() immediately
        → Timer.scheduledTimer(every interval)
            → refresh() on the main actor

ContentView.onDisappear
    → MemoryViewModel.stopMonitoring()
        → timer.invalidate()
```

Details:

- The default interval is **2 seconds**.
- The picker offers **1, 2, 5, and 10 seconds**.
- Changing the interval restarts the timer through `updateInterval(_:)`.
- “Refresh Now” calls `refresh()` directly.
- The selected interval is not persisted across launches.
- `MemoryViewModel` is marked `@MainActor`; collection runs on the main actor.

## 6. UI structure

The window is a vertical `ScrollView` with a minimum size of `600 × 500` and content-size-based window resizability.

### Memory Overview

- Three summary cards: `Total`, `Used`, `Reusable`.
- A usage bar based on `usedPercent`.
- Three swap cards: `Swap Total`, `Swap Used`, `Swap Free`.

### Detail (Logic Layer)

A grid showing:

```text
hardware  wired  compressed  app  purgeable  cache  available
```

Non-reclaimable values use red tones; reclaimable values use green.

### vm_stat (Physical Layer)

A grid showing:

```text
hardware  wired  compressed  active  inactive  spec  free  throt
```

### Memory Compression

A grid showing:

```text
compressed  original  ratio  saved
```

### Controls

- Segmented interval picker: 1s / 2s / 5s / 10s.
- “Refresh Now” button.

### About window

The app menu's **About SwiftFree** item opens a dedicated window containing:

- the app icon
- the app name and version (`1.0`)
- a one-sentence feature description
- the GitHub link `https://github.com/whynbnb/SwiftFree`
- the MIT open-source notice

## 7. Color rules

| Element | Rule |
|---|---|
| Used memory card and usage bar | Green ≤ 50%, yellow 50–80%, red > 80% |
| Swap Used card | Red when swap usage is above 50%, otherwise secondary |
| Reclaimable values | Green |
| Non-reclaimable values | Red or dim red |
| Physical-layer values | Secondary, except free/throttled in green |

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
| `CFBundleShortVersionString` | `1.0` |
| `CFBundleVersion` | `1` |
| `LSMinimumSystemVersion` | `13.0` |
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

- No history, charts, or data export.
- No menu-bar extra or notifications.
- No persisted settings.
- No CSV/TSV export in the app.
- `MemoryInfo.collect()` calls `fatalError` if `host_statistics64` fails; there is no in-app recovery path.
- The app has no tests, sandbox entitlements, signing, or notarization configuration.

For the underlying metrics, see [Memory model](memory-model.md). For build troubleshooting, see [Development](development.md).
