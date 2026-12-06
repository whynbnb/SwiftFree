# 开发指南

本文覆盖构建、实现细节、验证方法和排错。

## 1. 环境要求

| 工具 | 用途 |
|---|---|
| macOS | 所有实现 |
| `/bin/sh`、`sysctl`、`vm_stat`、`awk`、`sed`、`grep`、`tr`、`bc` | Shell 版本 |
| Swift 6.0+ / Xcode 16+ 命令行工具 | CLI 与 App |
| Xcode | 通过 `SwiftFree.xcodeproj` 开发 App |
| XcodeGen（可选） | 从 `project.yml` 重新生成 Xcode 工程 |
| `iconutil` | 重新生成 App 图标 |

平台最低版本：

- Shell：带标准命令行工具的当前 macOS。
- Swift CLI：macOS 15。
- Swift App：macOS 15。

两个 Swift 目标均使用 Swift 6 语言模式，因此启用严格并发检查。

没有第三方 Swift 包。

## 2. 构建与运行

### Shell

```sh
chmod +x shell/free.sh
./shell/free.sh
```

### Swift Package

```sh
swift build
```

这会构建 `SwiftFreeCore` 库、`SwiftFreeCli` 和 `SwiftFreeApp` 两个可执行产品。

### Swift CLI

```sh
swift build -c release --product SwiftFreeCli
.build/release/SwiftFreeCli
```

### SwiftUI App

```sh
swift build --product SwiftFreeApp
.build/debug/SwiftFreeApp
```

或：

```sh
swift run SwiftFreeApp
```

### App 包

```sh
./scripts/build-app.sh
open build/SwiftFree.app
```

App 包输出到 `build/SwiftFree.app`，根目录不再生成任何 `.app`。

### Xcode 工程

```sh
open SwiftFree.xcodeproj
```

命令行构建：

```sh
xcodebuild \
  -project SwiftFree.xcodeproj \
  -scheme SwiftFree \
  -configuration Debug \
  build
```

`SwiftFree` scheme 构建 App，`SwiftFreeCLI` scheme 构建命令行工具。两者都使用本地 `SwiftFreeCore` package 产品。

### App 图标

```sh
swift scripts/generate-icon.swift
```

脚本读取 `Assets/AppIconSource.png`，重新生成 Xcode 资源目录 `Sources/SwiftFreeApp/Resources/Assets.xcassets/AppIcon.appiconset`。Xcode 直接编译该资源目录；`scripts/build-app.sh` 会把它转换成 SwiftPM 所需的 `Contents/Resources/AppIcon.icns`。

## 3. 仓库与构建产物

`.gitignore` 排除了：

- `.build/`
- `build/`
- `.swiftpm/`
- `*.o`、`*.d`
- `DerivedData/`
- `.DS_Store`
- `AppIcon.icns`
- `AppIcon.iconset/`
- `*.app/`
- `xcuserdata/`
- `sample/`

纳入版本管理的内容包括根 Package、Swift 源码、Shell 脚本、Xcode 工程、Support 文件、脚本和文档。`SwiftFree.xcodeproj` 由 `project.yml` 生成；修改 target 或构建设置时应同时维护两者。

## 4. Shell 实现

`shell/free.sh` 的主要流程：

```text
解析参数
  → setup_colors
  → 循环
      → collect_memory
          → sysctl 页大小 / 总量 / 可用量
          → vm_stat 页面计数器
          → Swap 字段
          → 派生指标
      → print_table / print_csv / print_tsv
      → --expert 时 print_expert
      → 表格模式下 print_top
      → 需要重复时 sleep
```

实现要点：

- 启用 `set -e`，核心命令失败会终止脚本。
- `parse_pages` 使用 `grep`、`awk '{print $NF}'` 和 `tr -d '.'` 提取 `vm_stat` 行尾数字。
- Swap 解析器用正则提取 `total = ...`、`used = ...`、`free = ...`，并把 `K/M/G/T` 换算为 KB。
- `print_top` 把 `ps` 快照交给 awk。系统存在 `python3` 时，小的 `ctypes` 辅助程序调用 `proc_pid_rusage`，用 `phys_footprint` 替换 RSS；否则使用 RSS。
- `--precise` 对多进程分组调用 `/usr/bin/footprint --noCategories` 并解析 `Summary Footprint`。
- 专家行使用额外的 `vm.compressor_*`、`vm.page_*` 与 `vm.vm_page_*` sysctl。
- 人类可读格式化使用 `bc -l` 做除法。
- 只在 stdout 是 TTY 且 `NO_COLOR` 为空时启用颜色。
- Table 每次迭代都完整输出；CSV/TSV 表头只在第一次输出。
- 解析器依赖英文 `vm_stat` 标签。

## 5. Swift CLI 实现

| 文件 | 职责 |
|---|---|
| `Sources/SwiftFreeCore/MemoryInfo.swift` | 调用 `host_statistics64` 和 `sysctlbyname`（含内存压力 sysctl），暴露共享派生指标 |
| `Sources/SwiftFreeCore/ProcessUsage.swift` | 采集 `ps` 行、调用 `proc_pid_rusage`、分组并排序进程 |
| `Sources/SwiftFreeCli/main.swift` | 解析参数、执行循环、分发给 Formatter |
| `Sources/SwiftFreeCli/Formatter.swift` | 渲染 Table、CSV、TSV |

实现要点：

- 核心模型位于 `SwiftFreeCore`，由 CLI 和 App 共同导入。
- 页面计数器来自 `vm_statistics64_data_t`。
- `pageSize` 来自 `host_page_size`；可变全局变量 `vm_kernel_page_size` 在 Swift 6 下不满足并发安全。
- 总内存来自 `ProcessInfo.processInfo.physicalMemory`。
- `hw.memsize_usable`、`vm.swapusage`、`vm.compressor_*` 与 `vm.page_*`/`vm.vm_page_*` 通过 `sysctlbyname` 读取。
- 页面形态的 sysctl 值乘以内核页大小；字节形态的压缩器值除以 1024。
- `ProcessCollector` 运行 `ps` 获取 PID/运行时长/RSS/命令行，再用 `proc_pid_rusage(..., RUSAGE_INFO_V4, ...)` 读取 `ri_phys_footprint`。`--precise` 会对多进程分组调用 `/usr/bin/footprint`。
- `host_statistics64` 失败会触发 `fatalError`。
- 颜色只在 stdout 是 TTY 且 `NO_COLOR` 为空时启用。
- 重复模式使用 `Thread.sleep(forTimeInterval:)`。
- CSV/TSV 输出整数 KB，表头只打印一次。

## 6. SwiftUI App 实现

- `SwiftFreeApp` 是 `Sources/SwiftFreeApp/SwiftFreeApp.swift` 中的 `@main` 入口。
- `AppDelegate` 持有唯一的 `MemoryViewModel` 和 `StatusBarController`。
- App 启动时由 AppDelegate 开始监控，视图不再控制 Timer 生命周期。
- `MemoryInfo.pressureLevel` 来自 `kern.memorystatus_vm_pressure_level`（`1`/`2`/`4`）；`pressurePercent` 为 `100 - kern.memorystatus_level`。概览同时展示两者，`MemoryPressure+App.swift` 集中定义颜色与本地化等级名称。
- `MemoryViewModel` 标记为 `@MainActor`，发布 `info`、`interval`、`isLocked`、`lastUpdated`，以及进程快照 `processes`、`processGroup`、`processUseRSS`、`processPrecise`、`processLimit`、`processesUpdated`、`isCollectingProcesses`。
- `startMonitoring()` 立即刷新并创建一个重复 `Timer`。
- `setLocked(_:)` 暂停或重启 Timer；锁定期间 `refresh()` 仍可手动刷新。
- `updateInterval(_:)` 修改间隔，并在监控中且未锁定时重启 Timer。
- `setProcessCollection(_:)` 在“进程”页面可见时启动后台 `ProcessCollector` 任务，离开页面时取消；代数计数器会丢弃过期结果。
- `updateProcessGroup(_:)` 切换 `auto`/`cmd`/`none` 并立即重新采集。
- `updateProcessUseRSS(_:)` 在 `phys_footprint` 与 RSS 之间切换并重新采集；页面打开时从 `settings.processUseRSS` 读取上次选择。
- `updateProcessPrecise(_:)` 切换 footprint 去重并重新采集；页面打开时从 `settings.processPrecise` 读取上次选择。定时刷新在已有进程采集进行中时会跳过新任务。
- `updateProcessLimit(_:)` 将行数限制在 `1...200` 并重新采集；数值来自 `settings.processTopCount`。
- `StatusBarController` 创建 `NSStatusItem`，把图标与百分比绘制为一张非模板图片并按内核内存压力等级着色（绿/橙/红）；`NSMenu` 中折叠间隔子菜单、锁定、刷新、设置、关于、重启和退出操作。
- 重启使用 `NSWorkspace.OpenConfiguration.createsNewApplicationInstance`，新实例启动后退出当前进程。
- 设置项的 selector 使用 `showPreferences`；macOS 26 会为名为 `openSettings` 的 selector 自动添加齿轮图标，因此改名后菜单不再显示齿轮。
- 窗口标题栏也提供紧凑的间隔计时器菜单，状态项被隐藏时仍可切换。
- 工具栏的“更多”菜单通过 `StateExport` 导出 JSON 快照、保存窗口 PNG，并复制纯文本摘要；`MemoryInfo` 为导出实现了 `Codable`。
- `AppSettings` 将 `theme`、`language`、`menuBarEnabled`、`processUseRSS`、`processPrecise`、`processTopCount`、`showUsageBars`、`showMemoryPressure`、`showVMStat` 持久化到 `UserDefaults` 的 `settings.*` 键。
- `AppDelegate` 通过 `NSApp.appearance` 应用主题，根据 `menuBarEnabled` 创建或移除状态项，并在关闭最后一个窗口时返回 `!menuBarEnabled`。
- 本地化是轻量运行时方案：`AppSettings.text(_:zh:)` 和 `intervalTitle(_:)` 直接选择中英文，不依赖 `.strings` 资源。
- `SettingsView` 使用分组 `Form`，包含外观、界面、显示开关、进程（行数 Stepper）与菜单栏分区；`AppCommands` 替换系统关于/设置/退出菜单项并打开对应 `Window` 场景。
- `AppCommands` 不会响应设置变化，因此 `AppDelegate.updateAppMenuTitles()` 在语言切换时直接改写关于/设置/退出标题。
- App 通过 `import SwiftFreeCore` 使用与 CLI 相同的公式。
- 界面是 `NavigationSplitView`，左侧为侧边栏，右侧 `ScrollView` 包含概览、进程、详细、物理层、压缩分区。侧边栏顺序为概览、进程、详细、vm_stat；关闭 `settings.showVMStat` 时会过滤 `vm_stat`，概览中的进度条、压力卡片和 vm_stat 摘要也各自独立隐藏。
- “进程”页面用分段控件切换应用/命令/进程分组，渲染可配置的前 N 行；“详细”页面以紧凑的标签行镜像 `free -e`；`vm_stat` 页面增加压缩器、回收管线、累计 I/O、事件与对象缓存表格。
- 左侧栏保留系统原生半透明材质；右侧详情使用不透明的 `controlBackgroundColor` 背景。

## 7. 实现对比

| 方面 | Shell | Swift CLI | SwiftUI App |
|---|---|---|---|
| 采集 | 文本解析 | Mach + sysctl | Mach + sysctl |
| 模型位置 | `free.sh` 内函数 | `SwiftFreeCore` | `SwiftFreeCore` |
| 共享代码 | 无 | `SwiftFreeCore` | `SwiftFreeCore` |
| 人类格式化 | `bc` | Swift `String(format:)` | Swift `String(format:)` |
| CSV/TSV | 支持 | 支持 | 不支持 |
| 进程排行 | 可选 Python + footprint 兜底 | `proc_pid_rusage` + footprint | `proc_pid_rusage` |
| 重复机制 | `sleep` 循环 | `Thread.sleep` 循环 | `Timer` |
| 颜色控制 | TTY + `NO_COLOR` | TTY + `NO_COLOR` | SwiftUI 颜色 |
| 采集失败处理 | 非零退出 / 解析失败 | `fatalError` | `fatalError` |

Shell 实现有意保持单文件独立；Swift 目标共享 `SwiftFreeCore`，并通过一个根 Package 和一个 Xcode 工程对外提供。

## 8. 手动验证

项目没有自动化测试或 CI 配置。基本的对齐检查：

```sh
./shell/free.sh --csv --no-header
swift build -c release --product SwiftFreeCli
.build/release/SwiftFreeCli --csv --no-header
```

对比 21 个字段。出现小幅差异是正常的，因为两次快照时间不同，而且 Shell 与 Swift 走的是不同 API 路径。

还应验证：

- `--tsv` 输出制表符分隔。
- `-c 3` 恰好输出三行。
- `-c` 不带 `-s` 时使用 1 秒间隔。
- 重复 CSV/TSV 模式下表头只出现一次。
- `--top 3` 输出三行，`--top 0` 隐藏该段，`--top all --filter <词>` 能正确过滤。
- `--group auto`、`cmd`、`none` 的行数符合预期。
- `--expert` 会追加 `comp`、`disk`、`pageq`、`misc`、`faults` 行。
- `NO_COLOR=1` 能同时禁用 Shell 与 Swift CLI 的颜色。
- 管道输出 Swift CLI 时颜色被禁用。

## 9. 排错

### `free.sh: Permission denied`

```sh
chmod +x shell/free.sh
```

### Shell 输出没有颜色

stdout 不是 TTY 或设置了 `NO_COLOR` 时会禁用颜色。请在终端中测试，或取消 `NO_COLOR`。

### Swift CLI 重定向后仍有颜色

正常情况下不会；颜色取决于 `isatty` 与 `NO_COLOR`。如需强制纯文本，设置 `NO_COLOR=1`，或重定向 stdout / 通过管道输出。

### `hardware` 为 0

该机器没有提供 `hw.memsize_usable`。这是受支持的回退行为，不是错误。

### Swap 数值为 0

机器可能没有配置 Swap，或当前没有使用 Swap。在特殊环境下 `vm.swapusage` 也可能无法填充数值。

### `host_statistics64 failed`

Mach 调用返回错误。正常 macOS 上很少见。CLI 和 App 会直接终止，而不是带着部分数据继续运行。

### 旧版 macOS 上 App 构建失败

App 要求 macOS 15 和 Swift 6。请升级系统与 Xcode 工具链，或同时修改 `Package.swift` 和 `project.yml` 中的部署目标与 Swift 语言模式。

### `build/SwiftFree.app` 无法打开

该包没有签名。本地使用时，如有需要可移除 quarantine 属性：

```sh
xattr -dr com.apple.quarantine build/SwiftFree.app
```

对外分发需要签名和公证。

### App 图标缺失

从源图重新生成 Xcode 资源目录：

```sh
swift scripts/generate-icon.swift
```

然后重新打包或重新构建 Xcode App target。

### CSV 消费方需要总内存

CSV schema 有意省略 `total` 和 `hardware`。请单独获取总内存，例如 `sysctl -n hw.memsize`，或在消费方计算占比。

## 10. 已知限制与待优化项

- 没有自动化测试、CI、lint 或格式化配置。
- App 没有历史数据或图表；导出只覆盖当前 JSON 快照、窗口截图与文本摘要。
- 打包脚本没有代码签名或公证。
- Shell 解析器依赖英文标签和 `bc`。
- Xcode 工程设置由 `project.yml` 生成；修改 target 后需运行 `xcodegen generate`。
- 版本通过手动打 tag 管理，没有自动发布流水线。

## 11. 来源与许可证

项目从 [`x-cmd/x-cmd`](https://github.com/x-cmd/x-cmd) 的 `x free` 模块提取，并重写为独立工具。本地 `sample/free/` 目录保存了上游模块的参考副本。

仓库根目录采用 **MIT License**，见 [LICENSE](../../LICENSE)。注意 `sample/free/latest` 带有上游的 **AGPLv3** 声明。如果要分发 sample 或基于它派生，请单独确认适用许可。

SwiftFree 本身使用 DeepSeek V4.1 Flash / OpenCode 进行 Vibe Coding。
