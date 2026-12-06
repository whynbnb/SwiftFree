<p align="center">
  <img src="Sources/SwiftFreeApp/Resources/Assets.xcassets/AppIcon.appiconset/icon_256x256.png" width="128" alt="SwiftFree app icon">
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green.svg" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/Swift-6-orange.svg?logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/macOS-15%2B-blue.svg?logo=apple&logoColor=white" alt="macOS 15+">
</p>

# SwiftFree

> Vibe-coded with DeepSeek V4.1 Flash / OpenCode

A macOS memory usage viewer, extracted from [`x free`](https://github.com/x-cmd/x-cmd) and reimplemented as three standalone tools:

- **Shell** — single-file script, no build step
- **Swift CLI** — native Mach API, script-friendly, with top-process and expert views
- **SwiftUI app** — live dashboard with memory pressure, identity highlighting, vm_stat, top processes, a usage/pressure menu bar readout, export, and login-item support

<p align="center">
  <a href="docs/images/app-overview-en.png"><img src="docs/images/app-overview-en.png" width="900" alt="SwiftFree overview on macOS"></a>
</p>

Swift targets require macOS 15+ and Swift 6+. The shell script needs only standard macOS tools. On macOS 26 and later, the app uses the system's Liquid Glass appearance.

[中文](README.cn.md) · [Full documentation](docs/en/README.md)

## Quick start

```sh
# Shell
./shell/free.sh

# Swift CLI
swift build
.build/debug/SwiftFreeCli

# SwiftUI app bundle
./scripts/build-app.sh
open build/SwiftFree.app
```

The root `Package.swift` builds the shared core, CLI, and app. Open `SwiftFree.xcodeproj` for the Xcode targets.

## Documentation

| Guide | Contents |
|---|---|
| [Overview](docs/en/overview.md) | Architecture, repository layout, data flow |
| [Memory model](docs/en/memory-model.md) | Data sources, formulas, metric semantics |
| [CLI reference](docs/en/cli.md) | Options, output formats, CSV/TSV schema |
| [SwiftUI app](docs/en/app.md) | UI structure, menu bar, settings, Help, export, and app bundle |
| [Development](docs/en/development.md) | Build, internals, limitations, troubleshooting |

## Acknowledgements

This project was inspired by:

- [bilibili video BV1RyDpBEEnD](https://www.bilibili.com/video/BV1RyDpBEEnD)
- [bilibili video BV1zEd1BAEcq](https://www.bilibili.com/video/BV1zEd1BAEcq)
- [`x-cmd` free module](https://cn.x-cmd.com/mod/free), the upstream source of the memory metrics and algorithms

## License

[MIT](LICENSE)
