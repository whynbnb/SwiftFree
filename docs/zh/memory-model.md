# 内存模型

本文说明 SwiftFree 每个数字的来源、计算方式以及派生指标的含义。

所有内部计算都以 **KB** 为单位。终端表格再用二进制单位（`1024`）格式化为 `Ki`/`Mi`/`Gi`/`Ti`；CSV/TSV 始终输出原始 KB 数值。

## 1. 数据来源

### Swift CLI 与 SwiftUI App

Swift 实现通过两个原生 API 采集数据：

- `host_statistics64(..., HOST_VM_INFO64, ...)`：页面计数器。
- `sysctlbyname(...)`：内存大小和 Swap 信息。

### Shell

Shell 实现从命令输出中采集同样的信息：

- `sysctl -n hw.pagesize`
- `sysctl -n hw.memsize`
- `sysctl -n hw.memsize_usable`
- `sysctl vm.swapusage`
- `vm_stat`

它解析 `vm_stat` 输出的英文标签。

## 2. 原始计数器

| 字段 | Swift 来源 | Shell 来源 | 含义 |
|---|---|---|---|
| `pageSize` | `host_page_size` | `hw.pagesize` | 内核页大小（字节） |
| `totalBytes` | `physicalMemory` | `hw.memsize` | 已安装物理内存 |
| `usableBytes` | `hw.memsize_usable` | `hw.memsize_usable` | 系统可用内存；不存在时为 `0` |
| `free` | `free_count` | `Pages free` | 完全空闲页 |
| `active` | `active_count` | `Pages active` | 活跃页 |
| `inactive` | `inactive_count` | `Pages inactive` | 非活跃页 |
| `wired` | `wire_count` | `Pages wired down` | 被锁定、不可换出的页 |
| `speculative` | `speculative_count` | `Pages speculative` | 预读页 |
| `throttled` | `throttled_count` | `Pages throttled` | 被节流的页 |
| `purgeable` | `purgeable_count` | `Pages purgeable` | 可被系统清除的页 |
| `fileBacked` | `external_page_count` | `File-backed pages` | 文件缓存页 |
| `anonymous` | `internal_page_count` | `Anonymous pages` | 匿名应用内存 |
| `compressorStored` | `total_uncompressed_pages_in_compressor` | `Pages stored in compressor` | 压缩数据的原始大小 |
| `compressorOccupied` | `compressor_page_count` | `Pages occupied by compressor` | 压缩器占用的物理页 |
| `swapTotal` | `xsw_usage.xsu_total` | `vm.swapusage` 的 `total` | Swap 总量 |
| `swapUsed` | `xsw_usage.xsu_used` | `vm.swapusage` 的 `used` | 已用 Swap |
| `swapFree` | `xsw_usage.xsu_avail` | `vm.swapusage` 的 `free` | 可用 Swap |

`MemoryInfo` 还会采集累计事件计数器：`zero_fill_count`、`reactivations`、`pageins`、`pageouts`、`faults`、`cow_faults`、`lookups`、`hits`、`purges`、`decompressions`、`compressions`、`swapins`、`swapouts`。这些值以页数或事件次数表示，出现在 App 的 `vm_stat` 页面，不参与 KB 派生指标。

## 3. 派生指标

设 `pageKB = pageSize / 1024`。

```text
totalKB        = totalBytes / 1024
hardwareKB     = (usableBytes > 0 && totalBytes > usableBytes)
                 ? (totalBytes - usableBytes) / 1024
                 : 0

freeKB         = free        × pageKB
activeKB       = active      × pageKB
inactiveKB     = inactive    × pageKB
wiredKB        = wired       × pageKB
speculativeKB  = speculative × pageKB
throttledKB    = throttled   × pageKB
purgeableKB    = purgeable   × pageKB
fileBackedKB   = fileBacked  × pageKB
anonymousKB    = anonymous   × pageKB
compStoredKB   = compressorStored   × pageKB
compOccupiedKB = compressorOccupied × pageKB

kernelKB       = wiredKB
compressedKB   = compOccupiedKB
appKB          = anonymousKB - purgeableKB
cacheKB        = fileBackedKB
availableKB    = freeKB + throttledKB
reusableKB     = purgeableKB + cacheKB + availableKB
usedKB         = totalKB - reusableKB

compSavedKB    = max(compStoredKB - compOccupiedKB, 0)
compRatio      = compStoredKB > 0
                 ? floor(compOccupiedKB × 100 / compStoredKB)
                 : 0

usedPercent    = usedKB / totalKB × 100
swapUsedPercent = swapUsedKB / swapTotalKB × 100   （仅 App）
```

### 指标含义

| 指标 | 含义 |
|---|---|
| `hardware` | 固件/硬件保留、系统不可用的内存 |
| `wired` / `kernel` | 内核或驱动锁定的内存，不可换出 |
| `compressed` | 压缩器当前占用的物理内存 |
| `app` | 匿名应用内存减去可清除页 |
| `purgeable` | 内存压力下系统可回收的内存 |
| `cache` | 文件缓存页，通常可回收 |
| `available` | `free + throttled` |
| `reusable` | `purgeable + cache + available`，即“可回收”总量 |
| `used` | `total - reusable`，即“不易回收”的占用 |
| `compress saved` | 压缩前原始大小减去压缩器实际占用 |
| `compression ratio` | 压缩器占用占原始大小的百分比，越低越好 |

## 4. 两个有用的恒等式

macOS 上存在以下关系，上游实现也基于它们：

```text
total = hardware + wired + active + inactive + speculative
        + throttled + free + compressorOccupied

active + inactive + speculative = fileBacked + anonymous
```

因此：

```text
used     = hardware + wired + compressed + app
reusable = purgeable + cache + available
total    = used + reusable
```

这就是为什么 `used` 和 `reusable` 不是简单的 `total - free`：它们把缓存和可清除内存重新归类为可回收，同时把硬件保留、wired、压缩器和匿名应用内存归为占用。

## 5. 如何理解三层输出

表格刻意展示两个视角。

### 概览

- `Mem: total / used / reusable`
- `Swap: total / used / free`

`reusable` 回答的是“macOS 实际上还能拿回多少内存”。macOS 上 `free` 很低是正常现象，因为系统会用空闲内存做文件缓存。

### Detail（逻辑层）

- 不可回收一侧：`hardware`、`wired`、`compressed`、`app`
- 可回收一侧：`purgeable`、`cache`、`available`

`app` 是匿名内存减去可清除页，避免重复计算。`available` 刻意使用 `free + throttled`，而不是 `free + speculative`，与上游 `x free` 行为一致。

### vm_stat（物理层）

原始计数器：`hardware`、`wired`、`compressed`、`active`、`inactive`、`spec`、`free`、`throt`。

这些是内核自己的分类。它们用于理解逻辑层从何而来，而不是第二个独立的内存总量。

### 压缩信息

- `compressed`：压缩器占用的物理内存
- `original`：压缩器内数据的原始大小
- `ratio`：压缩后 ÷ 原始大小
- `saved`：原始大小 − 压缩后占用

`ratio = 53%` 表示压缩后占用原始大小的 53%，节省约 47%。

## 6. 注意事项与边界情况

- **页大小不固定。** Apple Silicon 通常使用 16 KiB 页，Intel Mac 可能是 4 KiB。SwiftFree 始终使用内核报告的页大小，而不是假设 4 KiB。
- **`hw.memsize_usable` 可能不存在。** 不存在时 `hardware` 为 `0`，逻辑层无法计入硬件保留，上面的恒等式可能无法精确平衡。
- **快照不是原子的。** sysctl 与 Mach/vm_stat 的读取时间略有差异，不同运行之间出现小幅偏差是正常的。
- **计数器是内核分类，不是严格的应用级分区。** 例如 purgeable 页是匿名/文件页的子集，而不是独立内存池。
- **Swift 中 `appKB` 已做下限保护。** 如果某次快照出现 `purgeable > anonymous`，`appKB` 会回退为 `0`，而不是触发无符号减法溢出。
- **`speculative` 不计入 `available`。** 它出现在物理层；根据它是文件页还是匿名页，会分别计入 `cache` 或 `app`。
- **Shell 解析器依赖英文 `vm_stat` 标签。** 它面向标准 macOS 输出，不适用于本地化或重新格式化的文本。
- **CSV/TSV 不含 `total` 和 `hardware`。** 需要占比的消费方必须自行获取总量。

## 7. 单位

- 内部模型：**KB**，使用二进制单位（`1 KB = 1024 bytes`）。
- 人类可读输出：`Ki`、`Mi`、`Gi`、`Ti`，除 `Ki` 外保留一位小数。
- CSV/TSV：整数 KB。
- Swap：模型中为 KB；Shell 会把 `sysctl` 的单位后缀（`K/M/G/T`）换算成 KB。
