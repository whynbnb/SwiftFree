# swift-free

> Made with Claude (Opus 4.6) Vibe Coding
>
> [中文版](README.cn.md)

macOS memory usage display tool — three implementations with identical functionality.

## Origin

Extracted from the [`x free`](https://github.com/x-cmd/x-cmd) module and reimplemented as standalone tools.

| Item | Value |
|------|-------|
| Source repo | [x-cmd/x-cmd](https://github.com/x-cmd/x-cmd) |
| Code location | `mod/free/` (`lib/main`, `lib/awk/darwin.awk`, `lib/awk/linux.awk`, `lib/awk/share.awk`) |
| Repo HEAD at extraction | `8cfe7bf6e618b0c57992bb7cff1b2ba4c978731b` |
| mod/free last modified | `b8c688f3ab5aac955f6f594816d5c737911e5a54` (2026-03-21) |
| mod/free first added | `4b2cc2ab`|
| Documentation | [x free cookbook](https://cn.x-cmd.com/mod/free/cookbook-1)|
| Video tutorial | [Bilibili](https://www.bilibili.com/video/BV1RyDpBEEnD) |

## Implementations

### 1. Shell (`shell/free.sh`)

Standalone single-file shell script, macOS only. No dependencies.

```sh
./shell/free.sh
./shell/free.sh --csv
./shell/free.sh -s 2 -c 5
```

### 2. Swift CLI (`swift-cli/`)

Native Swift implementation using Mach API (`host_statistics64`) — no shell-out.

```sh
cd swift-cli && swift build -c release
.build/release/SwiftFreeCli
.build/release/SwiftFreeCli --csv
.build/release/SwiftFreeCli -s 1 -c 10
```

### 3. SwiftUI App (`swift-app/`)

macOS desktop app with live-updating memory dashboard.

```sh
cd swift-app && swift build
.build/debug/SwiftFreeApp
```

## Output

All versions display:

- **Mem/Swap overview** — total, used, reusable (or free)
- **Detail layer** — hardware, wired, compressed, app, purgeable, cache, available
- **vm_stat layer** — raw page counters
- **Compression info** — stored, occupied, ratio, saved

CLI versions also support `--csv`, `--tsv`, `--no-header`, `-s N` (interval), `-c N` (count).

## License

This project is licensed under the [MIT License](LICENSE).
