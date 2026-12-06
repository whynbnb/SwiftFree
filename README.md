# SwiftFree

> Vibe-coded with DeepSeek V4.1 Flash / OpenCode

A macOS memory usage viewer, extracted from [`x free`](https://github.com/x-cmd/x-cmd) and reimplemented as three standalone tools:

- **Shell** — single-file script, no build step
- **Swift CLI** — native Mach API, script-friendly
- **SwiftUI app** — live memory dashboard

[中文](README.cn.md) · [Full documentation](docs/en/README.md)

## Quick start

```sh
# Shell
./shell/free.sh

# Swift CLI
cd swift-cli && swift build -c release
.build/release/SwiftFreeCli

# SwiftUI app
cd swift-app && swift build
.build/debug/SwiftFree
```

## Documentation

| Guide | Contents |
|---|---|
| [Overview](docs/en/overview.md) | Architecture, repository layout, data flow |
| [Memory model](docs/en/memory-model.md) | Data sources, formulas, metric semantics |
| [CLI reference](docs/en/cli.md) | Options, output formats, CSV/TSV schema |
| [SwiftUI app](docs/en/app.md) | UI structure, refresh lifecycle, app bundle |
| [Development](docs/en/development.md) | Build, internals, limitations, troubleshooting |

## License

[MIT](LICENSE)
