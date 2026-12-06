# SwiftUI 应用

SwiftUI 应用 `SwiftFree` 使用与 CLI 相同的指标模型，提供实时内存仪表盘。

## 1. 环境要求

- macOS 15 或更高版本
- Swift 6.0+ / Xcode 16+ 命令行工具
- 无第三方依赖

Swift Package 与 Xcode 工程的部署目标均为 macOS 15，并使用 Swift 6 语言模式构建。

## 2. 从源码运行

```sh
swift build --product SwiftFreeApp
.build/debug/SwiftFreeApp
```

或直接通过 SwiftPM 运行：

```sh
swift run SwiftFreeApp
```

使用 Xcode：

```sh
open SwiftFree.xcodeproj
```

选择 `SwiftFree` scheme 运行。

## 3. 构建 App 包

```sh
./scripts/build-app.sh
open build/SwiftFree.app
```

脚本会：

1. 执行 `swift build -c release --product SwiftFreeApp`。
2. 创建 `build/`，删除已有的 `build/SwiftFree.app`。
3. 创建 `Contents/MacOS` 和 `Contents/Resources`。
4. 把 release 二进制复制为 `Contents/MacOS/SwiftFree`。
5. 复制 `Support/Info.plist`。
6. 从资源目录生成 `Contents/Resources/AppIcon.icns`，并写入 `PkgInfo`。

该包没有代码签名或公证，适合本地使用；对外分发可能需要签名并通过 Gatekeeper 检查。

## 4. 源码结构

| 文件 | 职责 |
|---|---|
| `Sources/SwiftFreeApp/SwiftFreeApp.swift` | `@main` 入口、共享监视器/设置、窗口场景、应用菜单命令 |
| `Sources/SwiftFreeApp/AppSettings.swift` | 持久化主题、语言、菜单栏显示与口径，以及界面文案 |
| `Sources/SwiftFreeApp/StatusBarController.swift` | 菜单栏状态项、间隔子菜单、锁定与刷新操作、活动监视器快捷入口 |
| `Sources/SwiftFreeApp/MemoryPressure+App.swift` | 内存压力配色、菜单栏着色与本地化等级名称 |
| `Sources/SwiftFreeApp/StateExport.swift` | 当前内存与进程快照的 JSON 导出结构 |
| `Sources/SwiftFreeApp/ContentView.swift` | 左右分栏与仪表盘分区 |
| `Sources/SwiftFreeApp/MemoryIdentity.swift` | Detail 分段控件与列高亮使用的恒等关系分组 |
| `Sources/SwiftFreeApp/MemoryViewModel.swift` | 定时刷新、锁定状态、进程列表采集与发布快照 |
| `Sources/SwiftFreeApp/SettingsView.swift` | 设置窗口：外观、语言、显示开关、进程数量、菜单栏、登录项 |
| `Sources/SwiftFreeApp/LaunchAtLogin.swift` | 登录项开关及其系统状态的 `SMAppService` 封装 |
| `Sources/SwiftFreeApp/AboutView.swift` | 关于窗口：图标、版本、链接、MIT 说明 |
| `Sources/SwiftFreeApp/HelpView.swift` | 帮助窗口：分 tab 介绍界面、内存模型、进程口径与排查建议 |
| `Sources/SwiftFreeCore/MemoryInfo.swift` | 共享的 Mach/sysctl 采集与派生指标 |
| `Sources/SwiftFreeCore/ProcessUsage.swift` | 进程排行采集、分组与 `phys_footprint` 查询 |

App 通过 `import SwiftFreeCore` 使用共享模型，不再保存第二份指标代码。

## 5. 刷新生命周期

```text
AppDelegate.applicationDidFinishLaunching
    → MemoryViewModel.startMonitoring()
        → 立即 refresh()
        → Timer.scheduledTimer(按 interval 重复)
            → 在主 actor 上 refresh()

锁定
    → timer.invalidate()
    → 保留当前快照

解锁
    → refresh()
    → 按当前间隔重启 Timer
```

细节：

- AppDelegate 持有唯一的 `MemoryViewModel`；主窗口与菜单栏共享同一份快照。
- 默认刷新间隔为 **2 秒**。
- 菜单栏子菜单和窗口标题栏的计时器菜单都提供 **1、2、5、10 秒**。
- 修改间隔会通过 `updateInterval(_:)` 在监控运行且未锁定时重启 Timer。
- “Refresh Now” 直接调用 `refresh()`，锁定状态下也可手动刷新。
- 锁定会暂停自动刷新，但不清空当前数值。
- 主题、语言、显示开关、菜单栏显示状态与菜单栏口径通过 `UserDefaults` 持久化。
- 所选间隔与锁定状态不会跨启动保存。
- `MemoryViewModel` 标记为 `@MainActor`，内存采集在主 actor 上执行。
- 顶部进程列表只在“进程”页面可见时采集。`setProcessCollection(_:)` 负责启动/停止后台任务，并通过代数计数器丢弃离开页面或切换分组后返回的过期结果。

## 6. 界面结构

主窗口使用左右两栏 `NavigationSplitView`，最小尺寸 `720 × 520`，窗口大小随内容调整。

- **左侧栏**：分区列表，包含 `概览`、`进程`、`详细` 与 `vm_stat`；`vm_stat` 入口可在设置中隐藏。
- **右侧详情**：纵向 `ScrollView`，承载下面的仪表盘分区。

窗口采用标准的 macOS 分栏外观：左侧栏使用系统原生的半透明材质，右侧详情使用不透明的 `controlBackgroundColor`。概览卡片使用 `.ultraThinMaterial` 和细边框。

### Memory Overview

- 三张概览卡片：`Total`、`Used`、`Reusable`。
- 标题旁的信息图标给出活动监视器内存面板与 SwiftFree 的对应关系：物理内存 → 总量，已使用内存 ≈ 已用，已缓存文件 ≈ cache，已使用的交换 → Swap 已用。悬停卡片或 Detail 数值也会显示对应提示。
- 基于 `usedPercent` 的使用率进度条，带 `50%`、`80%` 刻度与标签，起点为 `0`，末端显示总内存。
- 三张 Swap 卡片：`Swap Total`、`Swap Used`、`Swap Free`。
- 基于 `swapUsedPercent` 的 Swap 进度条，同样带 `50%`、`80%` 刻度，末端显示 Swap 总量。
- **内存压力** 卡片：内核等级徽标（`正常` / `警告` / `严重`）、压力百分比（`100 - kern.memorystatus_level`），以及带 `50%`、`66%` 刻度的彩色压力条。信息按钮解释概念与两个 sysctl；压力条填充和徽标颜色跟随内核等级（绿 / 橙 / 红）。

### Detail（逻辑层）

网格显示：

```text
hardware  wired  compressed  app  purgeable  cache  available
```

不可回收项使用红色系，可回收项使用绿色。

标题右侧的分段控件可在 `总量`、`已用`、`可回收`、`可用` 之间切换恒等关系。切换后，方程条会显示当前数值与构成项，网格高亮相关列并淡化其他列；选择 `可用` 还会同步高亮 `vm_stat` 摘要中的 `free` 与 `throt`。点击概览中的 `总量` / `已用` / `可回收` 卡片，或点击网格中的任一数值，也可切换到对应关系；再次点击网格数值回到 `总量`。`≈` 表示各计数器采样时间略有先后，允许近似。

### 进程

`进程` 页面显示内存占用前列的进程（默认 15 个，可在设置中调整），对应上游 `x free --top`：

- 内存值来自 `proc_pid_rusage` 的 `phys_footprint`，这是“活动监视器”使用的内存口径，包含已压缩和已换出的脏页，因此可能远高于 RSS。带记忆的 **phys_footprint / RSS** 开关可改用 `ps` 的 RSS 排序。
- 带记忆的 **精确** 开关会对多进程分组调用 `/usr/bin/footprint`，去除共享内存重复计算；速度较慢，RSS 模式下会禁用。
- 标题旁的 info 图标承载物理占用/分组的简短提示，快照更新时间仍直接显示。
- 默认按 **应用** 分组：同一 `.app` 包内的辅助进程会合并，整个应用只占一行并显示进程数。分段控件还可切换 **命令**（按可执行路径分组）与 **进程**（每个 PID 一行）。
- 列包括排名、`MEM`、占物理内存比例、进程数、运行时长和进程名。
- 悬停某一行可查看完整命令行与对应 PID。
- 只有该页面可见时才会采集，离开页面即停止 `ps` 与 `proc_pid_rusage`。

### 详细

`详细` 入口紧跟在 `进程` 下方，用单个可滚动页面展示与命令行 `free -e` 相同的分组指标：

- **内存 / Swap** — CLI 风格表格：`total`、`used`、`reusable` 三列，`Mem:` 与 `Swap:` 两行；Mem 行的 reusable 后注有 `(=purgeable + cache + available)`。
- **Detail（逻辑层）** — `hardware`、`wired`、`compressed`、`app`、`purgeable`、`cache`、`available`。
- **vm_stat（物理层）** — `hardware`、`wired`、`compressed`、`active`、`inactive`、`spec`、`free`、`throt`。
- **内存压缩** — `compressed`、`original`、`ratio`、`saved`。
- **压缩器（sysctl）** — `acc-out`、`acc-in`、`acc-ratio`、`decompress`、`pool-limit`。
- **磁盘与 Swap I/O** — `page-in`、`page-out`、`swap-in`、`swap-out`。
- **回收管线（sysctl）** — `pageable-I`、`reusable`、`cleaned`、`cache-min`、`free-target`、`free-want`。
- **杂项计数器** — `shared-reg`、`realtime`、`reactiv`、`purged`。
- **缺页** — `tfault`、`cow`、`zero-fill`，按事件计数显示。

页面刻意不显示说明文字；将鼠标悬停在数值上可查看对应提示。字节大小为当前值，压缩器、磁盘、回收、重新激活、清除与缺页计数器为自启动以来的累计值。

### vm_stat 摘要

概览仪表盘显示紧凑的物理层网格：

```text
hardware  wired  compressed  active  inactive  spec  free  throt
```

标题右侧的 **查看全部** 链接会打开完整的 `vm_stat` 页面。

### vm_stat 页面

侧边栏的 `vm_stat` 项会打开独立页面，展示 `vm_statistics64` 的原始计数器：

- **页** — `free`、`active`、`inactive`、`speculative`、`throttled`、`wired down`、`purgeable`、`file-backed`、`anonymous`、`stored in compressor`、`occupied by compressor`。每行同时显示页数、人类可读大小，以及占物理页总数的比例。各计数器存在重叠，占比总和不一定为 100%；`stored in compressor` 表示原始数据大小，不是物理页占用，因此不显示占比。
- **压缩器（sysctl）** — `acc-in`、`acc-out`、`acc-ratio`、`pool-limit`、`decompressed`，来自 `vm.compressor_*` 与 `vm_statistics64`。
- **回收管线（sysctl）** — `pageable internal`、`reusable pages`、`cleaned`、`cache minimum`、`free target`、`free wanted`、`shared region`、`realtime`，来自 `vm.page_*` 与 `vm.vm_page_*`。
- **累计 I/O 与页面生命周期** — `page-in`、`page-out`、`swap-in`、`swap-out`、`reactivated`、`purged`，按自启动以来的累计大小显示。
- **自启动以来的事件** — `translation faults`、`copy-on-write`、`zero filled`、`reactivated`、`purged`、`compressions`、`decompressions`、`pageins`、`pageouts`、`swapins`、`swapouts`。
- **对象缓存** — `object lookups`、`object hits`。这些值由 `vm_statistics64` 提供，但 `vm_stat` 命令不显示。

将鼠标悬停在任意一行上可查看该计数器的简短说明。页面顶部显示内核页大小、物理页总数和总内存大小，并显示当前快照的更新时间；暂停自动刷新时会显示 **已锁定** 标记。

### 内存压缩

压缩指标紧跟在 vm_stat 摘要下方，并复用其中间四列，使 `compressed`、`original`、`ratio`、`saved` 分别对齐到 `compressed`、`active`、`inactive`、`spec` 下方。两行之间没有分隔线，文字使用相同的次要颜色，`saved` 保持绿色高亮。

### 工具栏与菜单栏

刷新间隔有两个入口：

**菜单栏状态项**

- 菜单栏项目跟随设置中的 **菜单栏显示**：**内存占用**（内存芯片图标 + 已用百分比）或 **内存压力**（仪表盘图标 + 压力百分比）。
- **内存占用** 口径下，数字与颜色都表示占用：50% 及以下绿色，50–80% 橙色，高于 80% 红色。
- **内存压力** 口径下，数字与颜色都跟随内核等级：绿色正常、橙色警告、红色严重；悬停提示会给出等级，并在可用时给压力百分比。
- 下拉菜单的摘要与所选口径一致，数字、颜色和摘要不会混用两种语义。
- 点击后显示菜单和当前口径的实时摘要。
- **刷新间隔** 子菜单提供 `1 秒`、`2 秒`、`5 秒`、`10 秒`，当前值带勾选。
- 同一个菜单还提供 **立即刷新**、**锁定刷新**、**打开主界面**、**活动监视器**、**设置…**、**关于**、**重启** 和 **退出**。**活动监视器** 会打开系统的 `/System/Applications/Utilities/Activity Monitor.app`，方便与 SwiftFree 的读数对照。
- 菜单文案保持简短，不重复 App 名称；该菜单中的 **退出** 不带快捷键。

**窗口标题栏**

- 紧凑的计时器菜单显示当前间隔，例如 `2s`。
- 展开后列出 `1 秒`、`2 秒`、`5 秒`、`10 秒`，当前值带勾选。
- 即使菜单栏状态项被菜单栏管理工具隐藏，也能在窗口内切换间隔。

窗口工具栏还包含：

- **Lock**：暂停自动刷新，并在概览标题旁显示 `Locked` 标记，用于固定当前数值。
- **Refresh Now**：立即采集一次最新快照。
- **更多**（省略号）— 最右侧菜单：
  - **导出当前状态…**：写出格式化 JSON，文件名为 `SwiftFree-YYYY-MM-DD-HHmmss.json`，包含界面展示的摘要、完整的 `MemoryInfo` 快照、内存压力状态以及当前采集到的进程排行。
  - **保存截图…**：把主窗口（含工具栏）保存为 `SwiftFree-YYYY-MM-DD-HHmmss.png`。
  - **复制摘要**：复制一段简短文本，包含总量、Swap、内存压力与前 5 个进程。
  - **帮助**：打开帮助窗口，四个 tab 分别介绍快速上手、内存模型、进程口径与排查建议。内容聚焦 macOS，并在页脚注明参考 x-cmd free。

### 关于窗口

应用菜单中的 **About SwiftFree** 会打开独立窗口，包含：

- App 图标
- 应用名称与版本（`1.1`）
- 一句话功能说明
- GitHub 链接 `https://github.com/whynbnb/SwiftFree`
- MIT 开源说明

### 帮助窗口

工具栏 **更多 > 帮助** 会打开固定尺寸的帮助窗口，包含四个 tab：

- **快速上手** — 三步读懂界面、常用操作，以及颜色刻度。
- **内存模型** — Detail 各字段、压缩与 Swap、恒等关系、vm_stat 页状态，以及红绿配色规则。
- **进程口径** — `phys_footprint` 与 RSS 的区别、分组方式、精确去重与表格列。
- **排查建议** — 内存压力等级、常见信号对应的处理方式，以及为什么不需要内存清理工具。

内容聚焦 macOS，不使用外部图片；页脚链接到 `https://free.x-cmd.com` 作为参考。

### 设置窗口

可从 **SwiftFree > Settings…**（`⌘,`）或菜单栏状态项的 **Settings…** 打开。

- **通用** — 主题（`跟随系统`、`浅色`、`深色`）通过 `NSApp.appearance` 应用到整个 App；语言（`跟随系统`、`中文`、`English`）切换后仪表盘、关于窗口、菜单栏菜单和设置窗口立即更新。`wired`、`compressed`、`purgeable` 等技术指标名保持英文，与 CLI 和系统计数器一致。
- **启动** — `登录时启动` 通过 `SMAppService` 注册登录项。开关读取系统实时状态，因此在 **系统设置 > 通用 > 登录项** 中的改动会在设置窗口重新激活时同步显示。若系统返回 `requiresApproval`，开关会打开登录项设置而不是重复注册。请把应用放在 `/Applications`；从 `build/` 注册的登录项会指向该临时路径。
- **进程** — `进程显示数量` 调整 Processes 页面采集的行数，范围 1–200，默认 15；重置按钮可恢复到 15。
- **显示** — `显示内存与 Swap 进度条`、`显示内存压力`、`显示 vm_stat`，三项默认开启。关闭 vm_stat 会同时移除侧边栏入口与概览中的 vm_stat/压缩摘要；关闭进度条会隐藏内存与 Swap 两条 bar；关闭内存压力会隐藏压力卡片，不影响菜单栏。
- **菜单栏** — 控制是否显示状态项，并可选择 `内存占用` 或 `内存压力`。图标、数字、颜色、悬停提示和下拉摘要都跟随该口径。关闭后 SwiftFree 会移除 `NSStatusItem`，不再占用菜单栏，并在关闭最后一个窗口后退出。

主题、语言、显示开关、菜单栏显示状态和菜单栏口径会跨启动保存；“进程”页面的 RSS、精确与显示数量偏好通过 `settings.processUseRSS`、`settings.processPrecise` 与 `settings.processTopCount` 持久化，显示开关使用 `settings.showUsageBars`、`settings.showMemoryPressure` 与 `settings.showVMStat`，菜单栏口径使用 `settings.menuBarMetric`；刷新间隔和锁定状态不会。

## 7. 颜色规则

| 元素 | 规则 |
|---|---|
| Used 卡片与进度条 | ≤ 50% 绿色，50–80% 黄色，> 80% 红色 |
| Swap Used 卡片与 Swap 进度条 | 相同阈值：≤ 50% 绿色，50–80% 黄色，> 80% 红色 |
| 可回收项 | 绿色 |
| 不可回收项 | 红色或暗红色 |
| 物理层数值 | 次要色，free/throttled 为绿色 |
| 进程内存 | 绿色 < 100 MiB，橙色 100–500 MiB，紫色 500 MiB–1 GiB，红色 ≥ 1 GiB |
| 菜单栏（内存占用口径） | ≤ 50% 绿色，50–80% 橙色，> 80% 红色，与使用率进度条一致 |
| 内存压力徽标、压力条与菜单栏（内存压力口径） | 绿色（正常）、橙色（警告）、红色（严重），跟随 `kern.memorystatus_vm_pressure_level` |

这些阈值只影响展示，不改变底层指标。

## 8. Bundle 元数据

生成的 `Info.plist` 包含：

| Key | 值 |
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

Bundle ID 由 app target 与 `Support/Info.plist` 共同确定，因此 SwiftPM 打包脚本和 Xcode 构建产出的身份一致。

## 9. 图标生成

```sh
swift scripts/generate-icon.swift
```

源图为 `Assets/AppIconSource.png`。脚本会：

1. 按 macOS 标准图标网格生成 1024×1024 主图：
   - 100 px 透明边距
   - 824×824 圆角方形内容区
   - 22.5% 圆角半径
2. 生成从 16×16 到 1024×1024 的全部 Xcode 标准尺寸。
3. 写入 `Sources/SwiftFreeApp/Resources/Assets.xcassets/AppIcon.appiconset` 及 `Contents.json`。

Xcode 通过 `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon` 编译该资源目录；SwiftPM 打包脚本 `scripts/build-app.sh` 会把同一套资源转换成 `Contents/Resources/AppIcon.icns`。

资源目录和源图都纳入 git；不再维护根目录下的 `AppIcon.icns` 或临时 iconset。

## 10. 当前限制

- 没有历史记录或图表。
- 没有通知。
- 主题、语言、菜单栏显示状态与菜单栏口径会保存；刷新间隔和锁定状态在启动时重置。
- 第三方菜单栏管理工具可能隐藏状态项，需要在对应工具中允许显示。
- 导出覆盖当前 JSON 快照、窗口截图与文本摘要；没有 CSV/TSV 或时间序列导出。
- “进程”页面提供可持久化的 RSS、精确开关与可调行数；`--filter` 与 `--top all` 仍仅在 CLI 中提供。
- `MemoryInfo.collect()` 在 `host_statistics64` 失败时调用 `fatalError`，没有应用内恢复路径。
- 没有测试、沙盒权限、签名或公证配置。

底层指标详见 [内存模型](memory-model.md)；构建排错详见 [开发指南](development.md)。
