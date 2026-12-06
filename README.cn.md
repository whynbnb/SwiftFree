<p align="center">
  <img src="Sources/SwiftFreeApp/Resources/Assets.xcassets/AppIcon.appiconset/icon_256x256.png" width="128" alt="SwiftFree App 图标">
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green.svg" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/Swift-6-orange.svg?logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/macOS-15%2B-blue.svg?logo=apple&logoColor=white" alt="macOS 15+">
</p>

# SwiftFree

> Vibe Coding而成（DeepSeek V4.1 Flash / OpenCode）

macOS 内存使用查看工具，源自 [`x free`](https://github.com/x-cmd/x-cmd)，重写为三个独立实现：

- **Shell** — 单文件脚本，无需构建
- **Swift CLI** — 原生 Mach API，适合脚本调用，支持进程排行与专家视图
- **SwiftUI App** — 实时仪表盘，包含内存压力、恒等关系高亮、vm_stat、进程排行、可切换口径的菜单栏读数、导出与登录时启动

<p align="center">
  <a href="docs/images/app-overview-zh.png"><img src="docs/images/app-overview-zh.png" width="900" alt="SwiftFree 概览界面"></a>
</p>

Swift 目标需要 macOS 15+ 与 Swift 6+；Shell 脚本仅需标准 macOS 工具。在 macOS 26 及以上，界面会使用系统的液态玻璃外观。

[English](README.md) · [完整文档](docs/zh/README.md)

## 快速开始

```sh
# Shell
./shell/free.sh

# Swift CLI
swift build
.build/debug/SwiftFreeCli

# SwiftUI App 包
./scripts/build-app.sh
open build/SwiftFree.app
```

根目录 `Package.swift` 负责构建共享核心、CLI 和 App；Xcode 开发请打开 `SwiftFree.xcodeproj`。

## 文档

| 文档 | 内容 |
|---|---|
| [总览](docs/zh/overview.md) | 架构、目录结构、数据流 |
| [内存模型](docs/zh/memory-model.md) | 数据来源、计算公式、指标含义 |
| [CLI 参考](docs/zh/cli.md) | 参数、输出格式、CSV/TSV 字段 |
| [SwiftUI 应用](docs/zh/app.md) | 界面结构、菜单栏、设置、帮助、导出与 App 打包 |
| [开发指南](docs/zh/development.md) | 构建、实现细节、限制与排错 |

## 鸣谢

本项目的灵感来源：

- [哔哩哔哩视频 BV1RyDpBEEnD](https://www.bilibili.com/video/BV1RyDpBEEnD)
- [哔哩哔哩视频 BV1zEd1BAEcq](https://www.bilibili.com/video/BV1zEd1BAEcq)
- [`x-cmd` free 模块](https://cn.x-cmd.com/mod/free)，内存指标与算法的上游实现

## 许可证

[MIT](LICENSE)
