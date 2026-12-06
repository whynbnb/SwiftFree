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
| `Sources/SwiftFreeApp/AppSettings.swift` | 持久化主题、语言、菜单栏设置与界面文案 |
| `Sources/SwiftFreeApp/StatusBarController.swift` | 菜单栏状态项、间隔子菜单、锁定与刷新操作 |
| `Sources/SwiftFreeApp/ContentView.swift` | 左右分栏与仪表盘分区 |
| `Sources/SwiftFreeApp/MemoryViewModel.swift` | 定时刷新、锁定状态与发布快照 |
| `Sources/SwiftFreeApp/SettingsView.swift` | 设置窗口：外观、语言、菜单栏 |
| `Sources/SwiftFreeApp/VisualEffectView.swift` | 玻璃背景与透明窗口配置 |
| `Sources/SwiftFreeApp/AboutView.swift` | 关于窗口：图标、版本、链接、MIT 说明 |
| `Sources/SwiftFreeCore/MemoryInfo.swift` | 共享的 Mach/sysctl 采集与派生指标 |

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
- 主题、语言和菜单栏显示状态通过 `UserDefaults` 持久化。
- 所选间隔与锁定状态不会跨启动保存。
- `MemoryViewModel` 标记为 `@MainActor`，采集在主 actor 上执行。

## 6. 界面结构

主窗口使用左右两栏 `NavigationSplitView`，最小尺寸 `720 × 520`，窗口大小随内容调整。

- **左侧栏**：分区列表，包含 `Overview` 与 `vm_stat`；后续新增监控项时扩展 `AppSection` 即可。
- **右侧详情**：纵向 `ScrollView`，承载下面的仪表盘分区。

窗口支持玻璃效果：`VisualEffectView` 通过 `NSVisualEffectView`（`.underWindowBackground`、`.behindWindow`）采样桌面背景，`WindowConfigurator` 将窗口设为透明并让内容延伸到标题栏下。概览卡片使用 `.ultraThinMaterial` 和细边框。

### Memory Overview

- 三张概览卡片：`Total`、`Used`、`Reusable`。
- 基于 `usedPercent` 的使用率进度条。
- 三张 Swap 卡片：`Swap Total`、`Swap Used`、`Swap Free`。

### Detail（逻辑层）

网格显示：

```text
hardware  wired  compressed  app  purgeable  cache  available
```

不可回收项使用红色系，可回收项使用绿色。

### vm_stat 摘要

概览仪表盘显示紧凑的物理层网格：

```text
hardware  wired  compressed  active  inactive  spec  free  throt
```

标题右侧的 **查看全部** 链接会打开完整的 `vm_stat` 页面。

### vm_stat 页面

侧边栏的 `vm_stat` 项会打开独立页面，展示 `vm_statistics64` 的原始计数器：

- **页** — `free`、`active`、`inactive`、`speculative`、`throttled`、`wired down`、`purgeable`、`file-backed`、`anonymous`、`stored in compressor`、`occupied by compressor`。每行同时显示页数、人类可读大小，以及占物理页总数的比例。各计数器存在重叠，占比总和不一定为 100%；`stored in compressor` 表示原始数据大小，不是物理页占用，因此不显示占比。
- **自启动以来的事件** — `translation faults`、`copy-on-write`、`zero filled`、`reactivated`、`purged`、`compressions`、`decompressions`、`pageins`、`pageouts`、`swapins`、`swapouts`。
- **对象缓存** — `object lookups`、`object hits`。这些值由 `vm_statistics64` 提供，但 `vm_stat` 命令不显示。

将鼠标悬停在任意一行上可查看该计数器的简短说明。页面顶部显示内核页大小、物理页总数和总内存大小，并显示当前快照的更新时间；暂停自动刷新时会显示 **已锁定** 标记。

### Memory Compression

网格显示：

```text
compressed  original  ratio  saved
```

### 工具栏与菜单栏

刷新间隔有两个入口：

**菜单栏状态项**

- 显示内存芯片图标和当前已用百分比，例如 `84%`。
- 点击后显示菜单和使用情况摘要。
- **刷新间隔** 子菜单提供 `1 秒`、`2 秒`、`5 秒`、`10 秒`，当前值带勾选。
- 同一个菜单还提供 **立即刷新**、**锁定刷新**、**打开主界面**、**设置…**、**关于**、**重启** 和 **退出**。
- 菜单文案保持简短，不重复 App 名称；该菜单中的 **退出** 不带快捷键。

**窗口标题栏**

- 紧凑的计时器菜单显示当前间隔，例如 `2s`。
- 展开后列出 `1 秒`、`2 秒`、`5 秒`、`10 秒`，当前值带勾选。
- 即使菜单栏状态项被菜单栏管理工具隐藏，也能在窗口内切换间隔。

窗口工具栏还包含：

- **Lock**：暂停自动刷新，并在概览标题旁显示 `Locked` 标记，用于固定当前数值。
- **Refresh Now**：立即采集一次最新快照。

### 关于窗口

应用菜单中的 **About SwiftFree** 会打开独立窗口，包含：

- App 图标
- 应用名称与版本（`1.0`）
- 一句话功能说明
- GitHub 链接 `https://github.com/whynbnb/SwiftFree`
- MIT 开源说明

### 设置窗口

可从 **SwiftFree > Settings…**（`⌘,`）或菜单栏状态项的 **Settings…** 打开。

- **外观** — `跟随系统`、`浅色`、`深色`。通过 `NSApp.appearance` 应用到整个 App。
- **界面** — `跟随系统`、`中文`、`English`。切换后仪表盘、关于窗口、菜单栏菜单和设置窗口立即更新；`wired`、`compressed`、`purgeable` 等技术指标名保持英文，与 CLI 和系统计数器一致。
- **菜单栏** — 控制是否显示状态项。关闭后 SwiftFree 会移除 `NSStatusItem`，不再占用菜单栏，并在关闭最后一个窗口后退出。

主题、语言和菜单栏显示状态会跨启动保存；刷新间隔和锁定状态不会。

## 7. 颜色规则

| 元素 | 规则 |
|---|---|
| Used 卡片与进度条 | ≤ 50% 绿色，50–80% 黄色，> 80% 红色 |
| Swap Used 卡片 | Swap 使用率超过 50% 时红色，否则次要色 |
| 可回收项 | 绿色 |
| 不可回收项 | 红色或暗红色 |
| 物理层数值 | 次要色，free/throttled 为绿色 |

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
| `CFBundleShortVersionString` | `1.0` |
| `CFBundleVersion` | `1` |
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

- 没有历史记录、图表或数据导出。
- 没有通知。
- 主题、语言和菜单栏显示状态会保存；刷新间隔和锁定状态在启动时重置。
- 第三方菜单栏管理工具可能隐藏状态项，需要在对应工具中允许显示。
- App 内没有 CSV/TSV 导出。
- `MemoryInfo.collect()` 在 `host_statistics64` 失败时调用 `fatalError`，没有应用内恢复路径。
- 没有测试、沙盒权限、签名或公证配置。

底层指标详见 [内存模型](memory-model.md)；构建排错详见 [开发指南](development.md)。
