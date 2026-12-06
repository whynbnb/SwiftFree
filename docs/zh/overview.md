# 总览

SwiftFree 是一个 macOS 内存使用查看工具。它把内核的原始虚拟机计数器重新组织成更容易理解的形式，并且区分“真正难以回收的占用”和“可回收内存”，而不是把所有非 free 页面都当作 used。

项目从 [`x-cmd`](https://github.com/x-cmd/x-cmd) 的 `x free` 模块提取而来，并用三种独立形式重新实现。

## 设计目标

- **解释可回收性。** 把不可回收占用、可清除内存、文件缓存和真正空闲页面区分开。
- **保持语义一致。** Shell、Swift CLI 和 SwiftUI App 使用同一套指标定义和输出结构。
- **使用原生数据源。** Swift 实现直接调用 Mach 和 sysctl；Shell 版本解析 `sysctl` 与 `vm_stat`。
- **兼顾人和脚本。** 终端里提供彩色表格，同时提供扁平 CSV/TSV 供工具消费。
- **找出真正的占用大户。** 使用 `phys_footprint` 列出内存占用前列的进程，支持应用分组以及可选的 RSS/精确模式。
- **该共享时共享。** Swift 目标共享 `SwiftFreeCore` 库，Shell 脚本仍保持单文件独立。

## 目录结构

| 路径 | 作用 |
|---|---|
| `Package.swift` | 根 Swift Package：核心库、CLI、App |
| `SwiftFree.xcodeproj/` | App 与 CLI 的 Xcode 工程 |
| `project.yml` | 用于重新生成 Xcode 工程的 XcodeGen 配置 |
| `shell/free.sh` | macOS 单文件 Shell 实现 |
| `Sources/SwiftFreeCore/MemoryInfo.swift` | 共享的 Mach/sysctl 采集与派生指标 |
| `Sources/SwiftFreeCore/ProcessUsage.swift` | 进程排行采集、分组与 `phys_footprint` 查询 |
| `Sources/SwiftFreeCli/main.swift` | CLI 参数解析与循环 |
| `Sources/SwiftFreeCli/Formatter.swift` | CLI Table、CSV、TSV 渲染 |
| `Sources/SwiftFreeApp/ContentView.swift` | 左右分栏与仪表盘界面 |
| `Sources/SwiftFreeApp/MemoryIdentity.swift` | Detail 分段控件与列高亮使用的恒等关系分组 |
| `Sources/SwiftFreeApp/MemoryPressure+App.swift` | 内存压力配色、菜单栏着色与本地化等级名称 |
| `Sources/SwiftFreeApp/StateExport.swift` | 当前内存与进程快照的 JSON 导出结构 |
| `Sources/SwiftFreeApp/MemoryViewModel.swift` | 定时刷新、锁定状态与进程列表采集 |
| `Sources/SwiftFreeApp/AppSettings.swift` | 持久化主题、语言、显示、进程、菜单栏与登录项偏好，以及界面文案 |
| `Sources/SwiftFreeApp/StatusBarController.swift` | 菜单栏读数、间隔子菜单、锁定与刷新操作 |
| `Sources/SwiftFreeApp/SettingsView.swift` | 通用、启动、显示、进程数量与菜单栏设置 |
| `Sources/SwiftFreeApp/LaunchAtLogin.swift` | 登录项开关的 `SMAppService` 封装 |
| `Sources/SwiftFreeApp/HelpView.swift` | 分 tab 介绍界面、内存模型、进程口径与排查建议的帮助窗口 |
| `Sources/SwiftFreeApp/SwiftFreeApp.swift` | `@main` 应用入口与窗口场景 |
| `Sources/SwiftFreeApp/AboutView.swift` | 关于窗口与应用菜单集成 |
| `Sources/SwiftFreeApp/Resources/Assets.xcassets` | Xcode App 图标资源目录 |
| `Assets/AppIconSource.png` | App 图标源图 |
| `Support/Info.plist` | App Bundle 元数据与 Bundle ID |
| `scripts/build-app.sh` | 从根 Package 构建 `.app` 包 |
| `scripts/generate-icon.swift` | 从源图重新生成 App 图标资源目录 |
| `sample/free/` | 上游 `x free` 参考代码（已被 git 忽略） |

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

Swift CLI 与 SwiftUI App 共享 `SwiftFreeCore` 库；Shell 脚本保留自己的指标实现，以维持单文件、低依赖的形态。

## 数据流

1. **采集**：从 Mach 和 sysctl 获取页面计数器与字节值。
2. **归一化**：按内核页大小把页面数换算成 KB。
3. **派生**：计算 `hardware`、`app`、`cache`、`available`、`reusable`、`used` 等面向用户的指标。
4. **渲染**：输出 Table、CSV、TSV 或 SwiftUI 视图；表格同时给出进程排行。
5. **重复**：CLI 通过 `-s`/`-c` 循环；App 通过 Timer 定时刷新，窗口或菜单栏可暂停并手动刷新。

## 三种实现对比

| | Shell | Swift CLI | SwiftUI App |
|---|---|---|---|
| 数据来源 | `sysctl` + `vm_stat` 文本 | Mach `host_statistics64` + sysctl | 与 Swift CLI 相同 |
| 构建 | 无需构建 | `swift build` | `swift build` |
| 输出 | Table / CSV / TSV | Table / CSV / TSV | 交互式仪表盘 |
| 进程排行 | 可选 Python 调用 `phys_footprint`，否则 RSS；`--precise` 修正 | `phys_footprint` + 分组/过滤 | `phys_footprint` 或 RSS + 分组/精确 |
| 循环模式 | `-s`、`-c` | `-s`、`-c` | Timer，1–10 秒 |
| 颜色控制 | TTY + `NO_COLOR` | TTY + `NO_COLOR` | SwiftUI 颜色 |
| 最低 macOS | 当前 macOS（含标准命令行工具） | 15 | 15 |
| 依赖 | `sysctl`、`vm_stat`、`awk`、`sed`、`grep`、`tr`、`bc`；进程详情可选 `python3`/`footprint` | 系统框架之外无依赖 | 系统框架之外无依赖 |

## 兼容性与范围

- **仅支持 macOS。** 独立工具面向 Darwin；上游 `sample/` 里还有 Linux awk 解析器，但没有接入这些实现。
- **没有 Linux 后端。** Swift CLI 和 App 都是 macOS 专用。
- **不保存历史。** 每次输出都是某一时刻的快照；App 不保存图表或历史数据。
- **采样并非原子。** `sysctl` 与 `vm_stat`/Mach 调用存在微小时间差，因此不同运行之间总量可能有少量漂移。

## 下一步

- 在 [内存模型](memory-model.md) 中理解公式。
- 在 [CLI 参考](cli.md) 中了解命令行契约。
- 在 [SwiftUI 应用](app.md) 中查看桌面界面。
- 在 [开发指南](development.md) 中构建和排查问题。
