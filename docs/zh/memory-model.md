# 内存模型

本文说明 SwiftFree 每个数字的来源、计算方式以及派生指标的含义。

所有内部计算都以 **KB** 为单位。终端表格再用二进制单位（`1024`）格式化为 `Ki`/`Mi`/`Gi`/`Ti`；CSV/TSV 始终输出原始 KB 数值。

## 1. 数据来源

### Swift CLI 与 SwiftUI App

Swift 实现通过两个原生 API 采集系统级内存数据：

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

### 进程排行采集

进程排行使用不同的数据源：

- `ps -ax -o pid=,etime=,rss=,command=`：PID、运行时长、RSS 与命令行。
- `proc_pid_rusage(pid, RUSAGE_INFO_V4, ...)`：`ri_phys_footprint`，即“活动监视器”使用的物理占用。
- `/usr/bin/footprint --noCategories`：`--precise` 模式用它去除同一分组内多个 PID 的共享内存重复计算。

Shell 实现可选地通过 `python3` 与 `ctypes` 调用 `proc_pid_rusage`；没有 Python 时回退到 RSS。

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
| `compressorInputBytes` | `vm.compressor_input_bytes` | 同名 sysctl | 自启动以来提交给压缩器的字节数 |
| `compressorCompressedBytes` | `vm.compressor_compressed_bytes` | 同名 sysctl | 自启动以来压缩器输出的字节数 |
| `compressorPoolSizeBytes` | `vm.compressor_pool_size` | 同名 sysctl | 压缩器内存池上限 |
| `pageableInternalPages` | `vm.page_pageable_internal_count` | 同名 sysctl | 可分页内部页 |
| `reusablePages` | `vm.page_reusable_count` | 同名 sysctl | 被视为可复用的页 |
| `realtimePages` | `vm.page_realtime_count` | 同名 sysctl | 为实时任务预留的页 |
| `sharedRegionPages` | `vm.page_shared_region_count` | 同名 sysctl | 共享区域页 |
| `cleanedPages` | `vm.page_cleaned_count` | 同名 sysctl | 已清理、可供复用的页 |
| `freeWanted` | `vm.page_free_wanted` | 同名 sysctl | 当前需要的空闲页数 |
| `pageFreeTargetPages` | `vm.vm_page_free_target` | 同名 sysctl | 虚拟内存维持的空闲页目标 |
| `fileCacheMinPages` | `vm.vm_page_filecache_min` | 同名 sysctl | 文件缓存最小水位线 |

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

compInputKB    = compressorInputBytes / 1024
compOutputKB   = compressorCompressedBytes / 1024
compPoolKB     = compressorPoolSizeBytes / 1024
compAccRatio   = compInputKB > 0
                 ? floor(compOutputKB × 100 / compInputKB)
                 : 0
decompressedKB = decompressions × pageKB

pageableInternalKB = pageableInternalPages × pageKB
reusablePagesKB    = reusablePages × pageKB
realtimeKB         = realtimePages × pageKB
sharedRegionKB     = sharedRegionPages × pageKB
cleanedKB          = cleanedPages × pageKB
pageFreeTargetKB   = pageFreeTargetPages × pageKB
fileCacheMinKB     = fileCacheMinPages × pageKB
pageInsKB          = pageIns × pageKB
pageOutsKB         = pageOuts × pageKB
swapInsKB          = swapIns × pageKB
swapOutsKB         = swapOuts × pageKB
reactivatedKB      = reactivations × pageKB
purgedKB           = purges × pageKB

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

## 5. 内存压力

内存压力回答的是另一个问题：**macOS 现在能否满足新的内存请求？** 它不等于 `已用 / 总量`。macOS 会主动用空闲内存做文件缓存，所以“已用”很高但压力正常是健康状态。

SwiftFree 读取两个 sysctl：

| sysctl | 含义 |
|---|---|
| `kern.memorystatus_vm_pressure_level` | `1` 正常、`2` 警告、`4` 严重；决定绿 / 橙 / 红配色。 |
| `kern.memorystatus_level` | 内核可用内存水平，`0...100`；SwiftFree 用 `100 - level` 表示压力，与活动监视器绘制的数值一致。 |

App 用状态徽标和 `0–100%` 压力条展示，填充颜色跟随内核等级；`50%` 与 `66%` 处的刻度分别对应常见的警告与严重转变点。菜单栏选择内存压力口径时，图标和百分比使用相同颜色；选择内存占用口径时，则跟随占用阈值。具体转变点会随 macOS 版本、内存大小与压缩器余量变化；颜色始终来自内核等级，刻度仅作参考。

内存压力不是：

- 已用内存百分比——文件缓存会抬高“已用”；
- Swap 使用量——Swap 可以已分配但并未频繁换页；
- App 申请的内存量。

## 6. 如何理解三层输出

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

### 进程排行

进程视图与系统级内存模型刻意分开：

- **`MEM`（`phys_footprint`）** 是 `proc_pid_rusage` 报告的物理占用，与“活动监视器”口径一致，包含已压缩内存、已换出的脏页以及 IOKit 相关内存。因此一个分组可能显示数 GB，而对应 RSS 只有几百 MB。
- **`RSS`** 是 `ps` 报告的常驻集大小。它会在每个进程中重复计算共享页，因此把所有进程的 RSS 相加可能超过物理内存。`--rss` 选择该模式。
- **分组内存** 是组内各进程 `phys_footprint` 之和。分组本身不会去除共享内存，`--precise` 才会用 `footprint` 的 `Summary Footprint` 去重。
- **分组规则** 与上游一致：`auto` 合并 `/Applications` 与 `/System/Applications` 下同一应用包的辅助进程；`cmd` 按可执行路径分组；`none` 每个 PID 一行。
- **运行时长** 取组内最老进程的时长，不做累加。

App 提供可持久化的 **phys_footprint / RSS** 与 **精确** 开关。精确模式会对多进程分组调用 `footprint`，在 RSS 模式下禁用。CLI 同样提供 `--rss` 与 `--precise`。

## 7. 注意事项与边界情况

- **页大小不固定。** Apple Silicon 通常使用 16 KiB 页，Intel Mac 可能是 4 KiB。SwiftFree 始终使用内核报告的页大小，而不是假设 4 KiB。
- **`hw.memsize_usable` 可能不存在。** 不存在时 `hardware` 为 `0`，逻辑层无法计入硬件保留，上面的恒等式可能无法精确平衡。
- **快照不是原子的。** sysctl 与 Mach/vm_stat 的读取时间略有差异，不同运行之间出现小幅偏差是正常的。
- **计数器是内核分类，不是严格的应用级分区。** 例如 purgeable 页是匿名/文件页的子集，而不是独立内存池。
- **Swift 中 `appKB` 已做下限保护。** 如果某次快照出现 `purgeable > anonymous`，`appKB` 会回退为 `0`，而不是触发无符号减法溢出。
- **`speculative` 不计入 `available`。** 它出现在物理层；根据它是文件页还是匿名页，会分别计入 `cache` 或 `app`。
- **Shell 解析器依赖英文 `vm_stat` 标签。** 它面向标准 macOS 输出，不适用于本地化或重新格式化的文本。
- **Shell 的进程快速路径是可选的。** 准确的 `phys_footprint` 需要 `python3`；没有时 Shell 回退到 RSS，`--precise` 仍可修正分组行。
- **压缩器与 I/O 累计值是自启动以来。** `acc-in`、`acc-out`、`decompressed`、`page-in` 等专家值是累计总量，不是当前占用。
- **CSV/TSV 不含 `total` 和 `hardware`。** 需要占比的消费方必须自行获取总量。

## 8. 单位

- 内部模型：**KB**，使用二进制单位（`1 KB = 1024 bytes`）。
- 人类可读输出：`Ki`、`Mi`、`Gi`、`Ti`，除 `Ki` 外保留一位小数。
- CSV/TSV：整数 KB。
- Swap：模型中为 KB；Shell 会把 `sysctl` 的单位后缀（`K/M/G/T`）换算成 KB。
