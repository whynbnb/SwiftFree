# SwiftUI 应用

SwiftUI 应用 `SwiftFree` 使用与 CLI 相同的指标模型，提供实时内存仪表盘。

## 1. 环境要求

- macOS 13 或更高版本
- Swift 5.9+ / Xcode Command Line Tools
- 无第三方依赖

Swift Package 与 Xcode 工程的部署目标均为 macOS 13。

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
| `Sources/SwiftFreeApp/SwiftFreeApp.swift` | `@main` 入口、窗口场景、应用菜单命令 |
| `Sources/SwiftFreeApp/AboutView.swift` | 关于窗口：图标、版本、链接、MIT 说明 |
| `Sources/SwiftFreeApp/ContentView.swift` | 仪表盘分区、控件、布局 |
| `Sources/SwiftFreeApp/MemoryViewModel.swift` | 定时刷新与发布状态 |
| `Sources/SwiftFreeCore/MemoryInfo.swift` | 共享的 Mach/sysctl 采集与派生指标 |

App 通过 `import SwiftFreeCore` 使用共享模型，不再保存第二份指标代码。

## 5. 刷新生命周期

```text
ContentView.onAppear
    → MemoryViewModel.startMonitoring()
        → 立即 refresh()
        → Timer.scheduledTimer(按 interval 重复)
            → 在主 actor 上 refresh()

ContentView.onDisappear
    → MemoryViewModel.stopMonitoring()
        → timer.invalidate()
```

细节：

- 默认刷新间隔为 **2 秒**。
- 选择器提供 **1、2、5、10 秒**。
- 修改间隔会通过 `updateInterval(_:)` 重启 Timer。
- “Refresh Now” 直接调用 `refresh()`。
- 所选间隔不会跨启动保存。
- `MemoryViewModel` 标记为 `@MainActor`，采集在主 actor 上执行。

## 6. 界面结构

窗口是一个纵向 `ScrollView`，最小尺寸 `600 × 500`，窗口大小随内容调整。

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

### vm_stat（物理层）

网格显示：

```text
hardware  wired  compressed  active  inactive  spec  free  throt
```

### Memory Compression

网格显示：

```text
compressed  original  ratio  saved
```

### 控件

- 分段式间隔选择器：1s / 2s / 5s / 10s。
- “Refresh Now” 按钮。

### 关于窗口

应用菜单中的 **About SwiftFree** 会打开独立窗口，包含：

- App 图标
- 应用名称与版本（`1.0`）
- 一句话功能说明
- GitHub 链接 `https://github.com/whynbnb/SwiftFree`
- MIT 开源说明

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
| `LSMinimumSystemVersion` | `13.0` |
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
- 没有菜单栏常驻或通知。
- 不保存设置。
- App 内没有 CSV/TSV 导出。
- `MemoryInfo.collect()` 在 `host_statistics64` 失败时调用 `fatalError`，没有应用内恢复路径。
- 没有测试、沙盒权限、签名或公证配置。

底层指标详见 [内存模型](memory-model.md)；构建排错详见 [开发指南](development.md)。
