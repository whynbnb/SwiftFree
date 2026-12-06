# Memory Model

This document explains every number SwiftFree reports, where it comes from, and how the derived metrics are calculated.

All internal arithmetic is performed in **kilobytes (KB)**. The terminal table formats values as `Ki`/`Mi`/`Gi`/`Ti` using binary units (`1024`), while CSV/TSV output stays in raw KB.

## 1. Data sources

### Swift CLI and SwiftUI app

The Swift implementations collect system-wide memory data with two native APIs:

- `host_statistics64(..., HOST_VM_INFO64, ...)` for page counters.
- `sysctlbyname(...)` for memory size and swap information.

### Shell

The shell implementation collects the same information from command output:

- `sysctl -n hw.pagesize`
- `sysctl -n hw.memsize`
- `sysctl -n hw.memsize_usable`
- `sysctl vm.swapusage`
- `vm_stat`

It parses the English labels emitted by `vm_stat`.

### Top-process collector

The process ranking uses different sources:

- `ps -ax -o pid=,etime=,rss=,command=` for PID, elapsed time, RSS, and the command line.
- `proc_pid_rusage(pid, RUSAGE_INFO_V4, ...)` for `ri_phys_footprint`, the physical footprint used by Activity Monitor.
- `/usr/bin/footprint --noCategories` for `--precise`, which deduplicates shared memory across the PIDs in one group.

The shell implementation optionally calls `proc_pid_rusage` through `python3` and `ctypes`; when Python is unavailable it falls back to RSS.

## 2. Raw counters

| Field | Swift source | Shell source | Meaning |
|---|---|---|---|
| `pageSize` | `host_page_size` | `hw.pagesize` | Kernel page size in bytes |
| `totalBytes` | `physicalMemory` | `hw.memsize` | Installed physical memory |
| `usableBytes` | `hw.memsize_usable` | `hw.memsize_usable` | Memory usable by the OS; `0` if unavailable |
| `free` | `free_count` | `Pages free` | Completely free pages |
| `active` | `active_count` | `Pages active` | Pages currently active |
| `inactive` | `inactive_count` | `Pages inactive` | Pages currently inactive |
| `wired` | `wire_count` | `Pages wired down` | Wired, non-pageable pages |
| `speculative` | `speculative_count` | `Pages speculative` | Speculatively read pages |
| `throttled` | `throttled_count` | `Pages throttled` | Throttled pages |
| `purgeable` | `purgeable_count` | `Pages purgeable` | Pages the system may purge |
| `fileBacked` | `external_page_count` | `File-backed pages` | File-backed pages (file cache) |
| `anonymous` | `internal_page_count` | `Anonymous pages` | Anonymous application memory |
| `compressorStored` | `total_uncompressed_pages_in_compressor` | `Pages stored in compressor` | Original uncompressed size of compressed data |
| `compressorOccupied` | `compressor_page_count` | `Pages occupied by compressor` | Physical pages used by the compressor |
| `swapTotal` | `xsw_usage.xsu_total` | `vm.swapusage` `total` | Total swap |
| `swapUsed` | `xsw_usage.xsu_used` | `vm.swapusage` `used` | Used swap |
| `swapFree` | `xsw_usage.xsu_avail` | `vm.swapusage` `free` | Available swap |
| `compressorInputBytes` | `vm.compressor_input_bytes` | same sysctl | Bytes submitted to the compressor since boot |
| `compressorCompressedBytes` | `vm.compressor_compressed_bytes` | same sysctl | Bytes produced by the compressor since boot |
| `compressorPoolSizeBytes` | `vm.compressor_pool_size` | same sysctl | Compressor pool size limit |
| `pageableInternalPages` | `vm.page_pageable_internal_count` | same sysctl | Pageable internal pages |
| `reusablePages` | `vm.page_reusable_count` | same sysctl | Pages considered reusable |
| `realtimePages` | `vm.page_realtime_count` | same sysctl | Pages reserved for realtime work |
| `sharedRegionPages` | `vm.page_shared_region_count` | same sysctl | Shared-region pages |
| `cleanedPages` | `vm.page_cleaned_count` | same sysctl | Pages already cleaned for reuse |
| `freeWanted` | `vm.page_free_wanted` | same sysctl | Free pages currently wanted |
| `pageFreeTargetPages` | `vm.vm_page_free_target` | same sysctl | Free-page target maintained by the VM |
| `fileCacheMinPages` | `vm.vm_page_filecache_min` | same sysctl | Minimum file-cache watermark |

`MemoryInfo` also captures cumulative event counters: `zero_fill_count`, `reactivations`, `pageins`, `pageouts`, `faults`, `cow_faults`, `lookups`, `hits`, `purges`, `decompressions`, `compressions`, `swapins`, and `swapouts`. These are page or event counts shown on the app's `vm_stat` page; they do not participate in the derived KB metrics.

## 3. Derived metrics

Let `pageKB = pageSize / 1024`.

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
swapUsedPercent = swapUsedKB / swapTotalKB × 100   (app only)
```

### What each metric means

| Metric | Meaning |
|---|---|
| `hardware` | Memory reserved by firmware/hardware and not usable by the OS |
| `wired` / `kernel` | Memory locked by the kernel or drivers; cannot be paged out |
| `compressed` | Physical memory currently occupied by the compressor |
| `app` | Anonymous application memory after subtracting purgeable pages |
| `purgeable` | Memory the system may reclaim under pressure |
| `cache` | File-backed pages, generally reclaimable |
| `available` | `free + throttled` pages |
| `reusable` | `purgeable + cache + available` — the headline "can be reclaimed" value |
| `used` | `total - reusable` — the headline "not easily reclaimable" value |
| `compress saved` | Original compressed size minus physical compressor usage |
| `compression ratio` | Physical compressor usage as a percentage of original size; lower is better |

## 4. Two useful identities

On macOS, the following relationships are used by the upstream implementation and explain why the model works:

```text
total = hardware + wired + active + inactive + speculative
        + throttled + free + compressorOccupied

active + inactive + speculative = fileBacked + anonymous
```

Therefore:

```text
used     = hardware + wired + compressed + app
reusable = purgeable + cache + available
total    = used + reusable
```

This is why `used` and `reusable` are not simply `total - free`: they reclassify cache and purgeable memory as reusable, while keeping hardware, wired, compressor, and anonymous application memory as used.

## 5. Memory pressure

Memory pressure answers a different question from `used / total`: **can macOS satisfy new memory requests right now?** macOS deliberately fills idle RAM with file cache, so a high used percentage with normal pressure is healthy.

SwiftFree reads two sysctls:

| sysctl | Meaning |
|---|---|
| `kern.memorystatus_vm_pressure_level` | `1` normal, `2` warning, `4` critical. Drives the green / amber / red colour. |
| `kern.memorystatus_level` | Kernel free-memory level, `0...100`. SwiftFree reports pressure as `100 - level`, the same value Activity Monitor plots. |

The app shows the state as a badge and a `0–100%` bar whose fill uses the level colour. Ticks mark `50%` and `66%`, the typical warning and critical transitions. When the menu bar is set to memory pressure, its icon and percentage use the same colour; in memory-usage mode they follow the usage thresholds instead. The exact transition points depend on the macOS version, memory size, and compressor headroom; the colour always follows the kernel level, so treat the ticks as guides rather than guarantees.

Memory pressure is not:

- the same as the `used` percentage — file cache inflates `used`;
- swap usage — swap can be allocated without active thrashing;
- the amount of memory apps have requested.

## 6. How to read the layers

The table deliberately shows two perspectives:

### Overview

- `Mem: total / used / reusable`
- `Swap: total / used / free`

Use `reusable` to answer “how much memory can macOS realistically give back?” A low `free` value is normal on macOS because the system fills spare memory with file cache.

### Detail (logic layer)

- Non-reclaimable side: `hardware`, `wired`, `compressed`, `app`
- Reclaimable side: `purgeable`, `cache`, `available`

`app` is anonymous memory minus purgeable pages, avoiding double counting. `available` is intentionally `free + throttled`, not `free + speculative`; this matches the upstream `x free` behavior.

### vm_stat (physical layer)

Raw counters: `hardware`, `wired`, `compressed`, `active`, `inactive`, `spec`, `free`, `throt`.

These are the kernel's own categories. They are useful for understanding where the logic layer comes from, not as a second independent memory total.

### Compression

- `compressed`: physical memory used by the compressor
- `original`: uncompressed size of the data held in the compressor
- `ratio`: compressed ÷ original
- `saved`: original − compressed

A ratio of `53%` means the compressor uses 53% of the original size and saves about 47%.

### Top processes

The process view is intentionally separate from the system-wide memory model:

- **`MEM` (`phys_footprint`)** is the physical footprint reported by `proc_pid_rusage`. It is the same measure Activity Monitor uses and includes compressed, swapped-out dirty, and IOKit-backed memory. This is why a group can be gigabytes while its RSS is only hundreds of megabytes.
- **`RSS`** is the resident set size from `ps`. It counts shared pages once per process, so summing RSS across processes can exceed physical memory. `--rss` selects this mode.
- **Group memory** is the sum of the member processes' `phys_footprint` values. Grouping does not remove shared memory by itself; that is what `--precise` does with `footprint`'s `Summary Footprint`.
- **Grouping** uses the upstream rules: `auto` merges helpers inside `/Applications` and `/System/Applications` app bundles; `cmd` groups by executable path; `none` keeps one PID per row.
- **Elapsed** for a group is the oldest member's elapsed time, not the sum.

The app exposes persisted **phys_footprint / RSS** and **Precise** switches. Precise calls `footprint` for multi-process groups and is disabled in RSS mode. The CLI also exposes `--rss` and `--precise` for the same modes.

## 7. Caveats and edge cases

- **Page size varies.** Apple Silicon typically uses 16 KiB pages; Intel Macs may use 4 KiB. SwiftFree always uses the kernel-reported page size instead of assuming 4 KiB.
- **`hw.memsize_usable` may be absent.** On systems without it, `hardware` becomes `0`. The logic layer then cannot account for reserved memory, so the identity above may not balance exactly.
- **Snapshots are not atomic.** Sysctl and Mach/vm_stat values are read at slightly different moments. Small differences between runs are expected.
- **Counters are kernel categories, not a strict application-level partition.** For example, purgeable pages are a subset of anonymous/file-backed memory rather than a separate pool.
- **`appKB` is clamped in Swift.** If a snapshot ever reported `purgeable > anonymous`, `appKB` falls back to `0` instead of trapping on unsigned subtraction.
- **Speculative pages are not part of `available`.** They appear in the physical layer, and depending on whether they are file-backed or anonymous they contribute to `cache` or `app`.
- **The shell parser depends on English `vm_stat` labels.** It is intended for standard macOS output, not localized or reformatted text.
- **The shell process fast path is optional.** Accurate `phys_footprint` values require `python3`; without it the shell falls back to RSS, and `--precise` can still correct grouped rows.
- **Compressor and I/O accumulators are since boot.** `acc-in`, `acc-out`, `decompressed`, `page-in`, and similar expert values are cumulative totals, not current usage.
- **CSV/TSV omit `total` and `hardware`.** Consumers that need percentages must obtain the total separately or derive it from the machine.

## 8. Units

- Internal model: **KB** using binary units (`1 KB = 1024 bytes`).
- Human output: `Ki`, `Mi`, `Gi`, `Ti` with one decimal place except `Ki`.
- CSV/TSV: integer KB values.
- Swap: reported in KB by the model; the shell converts the `sysctl` unit suffix (`K/M/G/T`) to KB.
