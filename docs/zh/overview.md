# 总览

SwiftFree 是一个 macOS 内存使用查看工具。它把内核的原始虚拟机计数器重新组织成更容易理解的形式，并且区分“真正难以回收的占用”和“可回收内存”，而不是把所有非 free 页面都当作 used。

项目从 [`x-cmd`](https://github.com/x-cmd/x-cmd) 的 `x free` 模块提取而来，并用三种独立形式重新实现。

## 设计目标

- **解释可回收性。** 把不可回收占用、可清除内存、文件缓存和真正空闲页面区分开。
- **保持语义一致。** Shell、Swift CLI 和 SwiftUI App 使用同一套指标定义和输出结构。
- **使用原生数据源。** Swift 实现直接调用 Mach 和 sysctl；Shell 版本解析 `sysctl` 与 `vm_stat`。
- **兼顾人和脚本。** 终端里提供彩色表格，同时提供扁平 CSV/TSV 供工具消费。
- **保持独立。** 每个实现都能单独构建和使用，不依赖共享运行时库。

## 目录结构

| 路径 | 作用 |
|---|---|
| `shell/free.sh` | macOS 单文件 Shell 实现 |
| `swift-cli/` | 原生 Swift 命令行工具 |
| `swift-cli/Sources/SwiftFreeCli/MemoryInfo.swift` | Mach/sysctl 采集与派生指标 |
| `swift-cli/Sources/SwiftFreeCli/Formatter.swift` | Table、CSV、TSV 渲染 |
| `swift-cli/Sources/SwiftFreeCli/main.swift` | 参数解析与循环 |
| `swift-app/` | SwiftUI 桌面应用 |
| `swift-app/Sources/SwiftFreeApp/ContentView.swift` | 仪表盘界面 |
| `swift-app/Sources/SwiftFreeApp/MemoryViewModel.swift` | 定时刷新状态 |
| `swift-app/Sources/SwiftFreeApp/MemoryInfo.swift` | 与 CLI 同源的指标模型 |
| `swift-app/scripts/build-app.sh` | 构建 `.app` 包 |
| `swift-app/scripts/generate-icon.swift` | 从 SF Symbol 生成 `AppIcon.icns` |
| `sample/free/` | 上游 `x free` 参考代码（当前未纳入 git） |

## 架构

```text
                  ┌─ shell/free.sh ── sysctl + vm_stat 文本
macOS 内核 ───────┤
                  ├─ SwiftFreeCli ─── host_statistics64 + sysctlbyname
                  └─ SwiftFree ────── 同一套 API，Timer 定时刷新
                                      │
                                      ▼
                              MemoryInfo 指标模型
                                      │
                ┌─────────────────────┼─────────────────────┐
                ▼                     ▼                     ▼
             三层表格              CSV / TSV            SwiftUI 仪表盘
```

三个实现没有共享 package，而是有意复制这份很小的指标模型，让每个实现都能作为独立产物存在。

## 数据流

1. **采集**：从 Mach 和 sysctl 获取页面计数器与字节值。
2. **归一化**：按内核页大小把页面数换算成 KB。
3. **派生**：计算 `hardware`、`app`、`cache`、`available`、`reusable`、`used` 等面向用户的指标。
4. **渲染**：输出 Table、CSV、TSV 或 SwiftUI 视图。
5. **重复**：CLI 通过 `-s`/`-c` 循环；App 通过 Timer 定时刷新。

## 三种实现对比

| | Shell | Swift CLI | SwiftUI App |
|---|---|---|---|
| 数据来源 | `sysctl` + `vm_stat` 文本 | Mach `host_statistics64` + sysctl | 与 Swift CLI 相同 |
| 构建 | 无需构建 | `swift build` | `swift build` |
| 输出 | Table / CSV / TSV | Table / CSV / TSV | 交互式仪表盘 |
| 循环模式 | `-s`、`-c` | `-s`、`-c` | Timer，1–10 秒 |
| 颜色控制 | TTY + `NO_COLOR` | 仅 TTY | SwiftUI 颜色 |
| 最低 macOS | 当前 macOS（含标准命令行工具） | 13 | 14 |
| 依赖 | `sysctl`、`vm_stat`、`awk`、`sed`、`grep`、`tr`、`bc` | 系统框架之外无依赖 | 系统框架之外无依赖 |

## 兼容性与范围

- **仅支持 macOS。** 独立工具面向 Darwin；上游 `sample/` 里还有 Linux awk 解析器，但没有接入这些实现。
- **没有 Linux 后端。** `swift-cli` 和 `swift-app` 都是 macOS 专用。
- **不保存历史。** 每次输出都是某一时刻的快照；App 不保存图表或历史数据。
- **采样并非原子。** `sysctl` 与 `vm_stat`/Mach 调用存在微小时间差，因此不同运行之间总量可能有少量漂移。

## 下一步

- 在 [内存模型](memory-model.md) 中理解公式。
- 在 [CLI 参考](cli.md) 中了解命令行契约。
- 在 [SwiftUI 应用](app.md) 中查看桌面界面。
- 在 [开发指南](development.md) 中构建和排查问题。
