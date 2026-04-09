# swift-free

> 由 Claude (Opus 4.6) Vibe Coding 制作
>
> [English](README.md)

macOS 内存使用情况显示工具 — 三种实现，功能完全一致。

## 来源

从 [`x free`](https://github.com/x-cmd/x-cmd) 模块提取并重新实现为独立工具。

| 项目 | 值 |
|------|----|
| 源仓库 | [x-cmd/x-cmd](https://github.com/x-cmd/x-cmd) |
| 代码位置 | `mod/free/` (`lib/main`, `lib/awk/darwin.awk`, `lib/awk/linux.awk`, `lib/awk/share.awk`) |
| 提取时仓库 HEAD | `8cfe7bf6e618b0c57992bb7cff1b2ba4c978731b` |
| mod/free 最后修改 | `b8c688f3ab5aac955f6f594816d5c737911e5a54` (2026-03-21) |
| mod/free 首次添加 | `4b2cc2ab` |
| 文档 | [x free cookbook](https://cn.x-cmd.com/mod/free/cookbook-1) |
| 视频教程 | [Bilibili](https://www.bilibili.com/video/BV1RyDpBEEnD) |

## 实现版本

### 1. Shell 脚本 (`shell/free.sh`)

独立单文件 shell 脚本，仅限 macOS，无依赖。

```sh
./shell/free.sh
./shell/free.sh --csv
./shell/free.sh -s 2 -c 5
```

### 2. Swift CLI (`swift-cli/`)

原生 Swift 实现，直接调用 Mach API (`host_statistics64`)，无需 shell out。

```sh
cd swift-cli && swift build -c release
.build/release/SwiftFreeCli
.build/release/SwiftFreeCli --csv
.build/release/SwiftFreeCli -s 1 -c 10
```

### 3. SwiftUI 桌面应用 (`swift-app/`)

macOS 桌面应用，实时更新内存仪表盘。

```sh
cd swift-app && swift build
.build/debug/SwiftFreeApp
```

## 输出内容

三个版本均显示：

- **Mem/Swap 概览** — total, used, reusable（或 free）
- **Detail 逻辑层** — hardware, wired, compressed, app, purgeable, cache, available
- **vm_stat 物理层** — 原始页面计数器
- **压缩信息** — stored, occupied, ratio, saved

CLI 版本还支持 `--csv`, `--tsv`, `--no-header`, `-s N`（刷新间隔）, `-c N`（刷新次数）。

## 许可证

本项目采用 [MIT 许可证](LICENSE)。
