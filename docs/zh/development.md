# 开发指南

本文覆盖构建、实现细节、验证方法和排错。

## 1. 环境要求

| 工具 | 用途 |
|---|---|
| macOS | 所有实现 |
| `/bin/sh`、`sysctl`、`vm_stat`、`awk`、`sed`、`grep`、`tr`、`bc` | Shell 版本 |
| Swift 5.9+ / Xcode Command Line Tools | CLI 与 App |
| `iconutil` | 重新生成 App 图标 |

平台最低版本：

- Shell：带标准命令行工具的当前 macOS。
- Swift CLI：macOS 13。
- Swift App：macOS 14。

没有第三方 Swift 包。

## 2. 构建与运行

### Shell

```sh
chmod +x shell/free.sh
./shell/free.sh
```

### Swift CLI

```sh
cd swift-cli
swift build -c release
.build/release/SwiftFreeCli
```

### SwiftUI App

```sh
cd swift-app
swift build
.build/debug/SwiftFree
```

### App 包

```sh
cd swift-app
./scripts/build-app.sh
open SwiftFree.app
```

### App 图标

```sh
swift swift-app/scripts/generate-icon.swift
```

图标对直接运行二进制不是必需的，但打包 `.app` 并显示图标时需要。

## 3. 仓库与构建产物

`.gitignore` 排除了：

- `.build/`
- `.swiftpm/`
- `*.o`、`*.d`
- `DerivedData/`
- `.DS_Store`
- `AppIcon.icns`
- `AppIcon.iconset/`
- `*.app/`

因此纳入版本管理的主要是脚本、Swift 源码、package manifest 和文档。`sample/` 是上游参考代码的本地副本，当前未纳入 git。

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
      → 需要重复时 sleep
```

实现要点：

- 启用 `set -e`，核心命令失败会终止脚本。
- `parse_pages` 使用 `grep`、`awk '{print $NF}'` 和 `tr -d '.'` 提取 `vm_stat` 行尾数字。
- Swap 解析器用正则提取 `total = ...`、`used = ...`、`free = ...`，并把 `K/M/G/T` 换算为 KB。
- 人类可读格式化使用 `bc -l` 做除法。
- 只在 stdout 是 TTY 且 `NO_COLOR` 为空时启用颜色。
- Table 每次迭代都完整输出；CSV/TSV 表头只在第一次输出。
- 解析器依赖英文 `vm_stat` 标签。

## 5. Swift CLI 实现

| 文件 | 职责 |
|---|---|
| `main.swift` | 解析参数、执行循环、分发给 Formatter |
| `MemoryInfo.swift` | 调用 `host_statistics64` 和 `sysctlbyname`，暴露派生指标 |
| `Formatter.swift` | 渲染 Table、CSV、TSV |

实现要点：

- 页面计数器来自 `vm_statistics64_data_t`。
- `pageSize` 来自 `vm_kernel_page_size`。
- 总内存来自 `ProcessInfo.processInfo.physicalMemory`。
- `hw.memsize_usable` 和 `vm.swapusage` 通过 `sysctlbyname` 读取。
- `host_statistics64` 失败会触发 `fatalError`。
- 颜色只根据 `isatty(STDOUT_FILENO)` 判断。
- 重复模式使用 `Thread.sleep(forTimeInterval:)`。
- CSV/TSV 输出整数 KB，表头只打印一次。

## 6. SwiftUI App 实现

- `FreeApp` 是 `@main` 入口。
- `ContentView` 持有 `@StateObject MemoryViewModel`。
- `MemoryViewModel` 标记为 `@MainActor`，发布 `info` 和 `interval`。
- `startMonitoring()` 立即刷新并创建一个重复 `Timer`。
- `stopMonitoring()` 使 Timer 失效。
- `updateInterval(_:)` 修改间隔，并在监控中时重启 Timer。
- 视图通过 `onAppear`/`onDisappear` 启停监控。
- App 使用与 CLI 相同的公式，并额外提供 `usedPercent` 和 `swapUsedPercent`。
- 界面是 `ScrollView`，包含概览、逻辑层、物理层、压缩和控制区。

## 7. 实现对比

| 方面 | Shell | Swift CLI | SwiftUI App |
|---|---|---|---|
| 采集 | 文本解析 | Mach + sysctl | Mach + sysctl |
| 模型位置 | `free.sh` 内函数 | `MemoryInfo.swift` | `MemoryInfo.swift` |
| 共享代码 | 无 | 无 | 无 |
| 人类格式化 | `bc` | Swift `String(format:)` | Swift `String(format:)` |
| CSV/TSV | 支持 | 支持 | 不支持 |
| 重复机制 | `sleep` 循环 | `Thread.sleep` 循环 | `Timer` |
| 颜色控制 | TTY + `NO_COLOR` | 仅 TTY | SwiftUI 颜色 |
| 采集失败处理 | 非零退出 / 解析失败 | `fatalError` | `fatalError` |

这种重复是有意为独立产物服务的。未来可以抽取共享 Swift package 和等价的 Shell 规范，但当前项目优先保持简单。

## 8. 手动验证

项目没有自动化测试或 CI 配置。基本的对齐检查：

```sh
./shell/free.sh --csv --no-header
(cd swift-cli && swift build -c release >/dev/null)
swift-cli/.build/release/SwiftFreeCli --csv --no-header
```

对比 21 个字段。出现小幅差异是正常的，因为两次快照时间不同，而且 Shell 与 Swift 走的是不同 API 路径。

还应验证：

- `--tsv` 输出制表符分隔。
- `-c 3` 恰好输出三行。
- `-c` 不带 `-s` 时使用 1 秒间隔。
- 重复 CSV/TSV 模式下表头只出现一次。
- `NO_COLOR=1` 能禁用 Shell 颜色。
- 管道输出 Swift CLI 时颜色被禁用。

## 9. 排错

### `free.sh: Permission denied`

```sh
chmod +x shell/free.sh
```

### Shell 输出没有颜色

stdout 不是 TTY 或设置了 `NO_COLOR` 时会禁用颜色。请在终端中测试，或取消 `NO_COLOR`。

### Swift CLI 重定向后仍有颜色

正常情况下不会；颜色取决于 `isatty`。如需强制纯文本，重定向 stdout 或通过管道输出。与 Shell 不同，它不读取 `NO_COLOR`。

### `hardware` 为 0

该机器没有提供 `hw.memsize_usable`。这是受支持的回退行为，不是错误。

### Swap 数值为 0

机器可能没有配置 Swap，或当前没有使用 Swap。在特殊环境下 `vm.swapusage` 也可能无法填充数值。

### `host_statistics64 failed`

Mach 调用返回错误。正常 macOS 上很少见。CLI 和 App 会直接终止，而不是带着部分数据继续运行。

### 旧版 macOS 上 App 构建失败

App 要求 macOS 14。可以升级系统，或降低平台版本并把双参数 `onChange(of:)` 改成旧版兼容写法。

### `SwiftFree.app` 无法打开

该包没有签名。本地使用时，如有需要可移除 quarantine 属性：

```sh
xattr -dr com.apple.quarantine SwiftFree.app
```

对外分发需要签名和公证。

### App 没有图标

`AppIcon.icns` 需要单独生成：

```sh
swift swift-app/scripts/generate-icon.swift
```

然后重新打包。

### CSV 消费方需要总内存

CSV schema 有意省略 `total` 和 `hardware`。请单独获取总内存，例如 `sysctl -n hw.memsize`，或在消费方计算占比。

## 10. 已知限制与待优化项

- Shell 与 Swift CLI 的 `NO_COLOR` 行为不一致。
- 命名遗留：`Usage: FreeCLI`、`CFBundleName`/`CFBundleDisplayName` = `Free`、Bundle ID `com.swift-free.FreeApp`。
- `appKB = anonymousKB - purgeableKB` 存在 `UInt64` 下溢风险。
- 没有自动化测试、CI、lint 或格式化配置。
- App 没有历史数据、图表或导出。
- 打包脚本没有代码签名或公证。
- Shell 解析器依赖英文标签和 `bc`。
- 没有共享核心库；指标公式在多个实现中重复。
- 没有版本管理或发布自动化。

## 11. 来源与许可证

项目从 [`x-cmd/x-cmd`](https://github.com/x-cmd/x-cmd) 的 `x free` 模块提取，并重写为独立工具。本地 `sample/free/` 目录保存了上游模块的参考副本。

仓库根目录采用 **MIT License**，见 [LICENSE](../../LICENSE)。注意 `sample/free/latest` 带有上游的 **AGPLv3** 声明。如果要分发 sample 或基于它派生，请单独确认适用许可。

SwiftFree 本身使用 DeepSeek V4.1 Flash / OpenCode 进行 Vibe Coding。
