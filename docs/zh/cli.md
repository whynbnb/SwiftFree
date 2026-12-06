# CLI 参考

SwiftFree 提供两个接口一致的命令行实现：

- `shell/free.sh`
- 根 Package 产品 `SwiftFreeCli`

两者默认输出人类可读表格（包含上游 `x free` 的进程排行），并支持扁平 CSV/TSV。表格还提供可选的专家模式，展示压缩器、回收管线与累计 I/O 计数器。

## 1. 用法

```sh
./shell/free.sh [参数]
SwiftFreeCli [参数]

./shell/free.sh top [N|all] [参数]
SwiftFreeCli top [N|all] [参数]
```

## 2. 参数

| 参数 | 含义 |
|---|---|
| `--csv` | 每个快照输出一行扁平 CSV |
| `--tsv` | 每个快照输出一行扁平 TSV |
| `--no-header` | CSV/TSV 不输出表头 |
| `-s N`, `--seconds N` | 每 `N` 秒重复输出 |
| `-c N`, `--count N` | 输出 `N` 次后退出 |
| `-n N`, `--top N` | 显示内存占用前 `N` 个进程（默认 `10`；`0` 隐藏；`all` 显示全部匹配项） |
| `-g MODE`, `--group MODE` | 分组方式：`auto`（应用包）、`cmd`（可执行路径）、`none`（不分组） |
| `-f REGEX`, `--filter REGEX` | 只保留命令行匹配正则的进程 |
| `--rss` | 使用 `ps` 的 RSS 排序，而不是 `phys_footprint` |
| `-p`, `--precise` | 对多进程分组调用 `footprint`，去除共享内存重复计算 |
| `-e`, `--expert` | 在表格后附加压缩器、回收、磁盘、杂项与缺页行 |
| `-h`, `--help` | 显示用法并退出 |

说明：

- `top` 是默认表格加 `--top` 的别名；`top 5` 与 `--top 5` 等价。
- 同时给出多个格式参数时，**最后一个生效**。
- 两个实现都会忽略未知参数。
- `--no-header` 只影响 CSV/TSV；Table 始终带自己的标题行。
- `--top` 与 `--expert` 只影响表格输出；CSV/TSV 保持固定的 21 列结构。
- 两个实现都会校验 `-s`/`-c`（正整数）、`--top`（非负整数或 `all`）与 `--group`（`auto`、`cmd` 或 `none`）；非法或缺失的值会输出错误并以状态 `1` 退出。

## 3. 循环行为

| 输入 | 结果 |
|---|---|
| 无 `-s`、无 `-c` | 输出一次后退出 |
| 只有 `-c N` | 每隔 1 秒输出一次，共 `N` 次 |
| 只有 `-s N` | 每 `N` 秒输出一次，永不停止 |
| `-s N -c M` | 每 `N` 秒输出一次，共 `M` 次 |

CSV/TSV 只在**第一次**输出表头。表格格式每次都会输出完整表格、可选的专家行和进程排行。

按 `Ctrl-C` 终止进程。Shell 版本中被打断的 `sleep` 以状态码 `130` 退出。

## 4. 表格输出

```text
                total       used   reusable
  Mem:        16.0 Gi    13.5 Gi     2.5 Gi (=purgeable + cache + available)
  Swap:        3.0 Gi     1.8 Gi     1.2 Gi


             hardware      wired compressed        app  purgeable      cache available
  Detail:    722.7 Mi     2.4 Gi     7.4 Gi     3.1 Gi    62.5 Mi     2.2 Gi   157.7 Mi (=free + throt)

             hardware      wired compressed     active   inactive       spec       free      throt
  vm_stat    722.7 Mi     2.4 Gi     7.4 Gi     2.8 Gi     2.6 Gi    83.5 Mi   157.7 Mi       0 Ki

                                 compressed   original      ratio      saved
                                     7.4 Gi     13.7 Gi        53%     6.3 Gi


  Top 10 processes by MEM with --group auto

         MEM      ELAPSED    CNT  PID                   COMMAND
      1.8 Gi     02:14:10     12  624|651|...           /Applications/Safari.app
    702.3 Mi     01:03:44      3  812|817|...           /Applications/Xcode.app
    318.0 Mi     03:20:09      2  2401|2415             /opt/homebrew/bin/node
```

表格包含：

1. **Mem / Swap 概览** — total、used、reusable；swap total/used/free。
2. **Detail（逻辑层）** — hardware、wired、compressed、app、purgeable、cache、available。
3. **vm_stat（物理层）** — 原始 active/inactive/spec/free/throt 计数器。
4. **压缩信息** — compressed、original、ratio、saved。
5. **进程排行** — 按内存排序的分组或 PID。

各指标含义见 [内存模型](memory-model.md)。

## 5. 进程排行

该部分与上游 `x free` 对齐：

- **内存来源。** 默认使用 `proc_pid_rusage` 的 `phys_footprint`，与“活动监视器”口径一致。`--rss` 改用 `ps` 报告的 RSS，会重复计算共享内存。
- **分组方式。**
  - `auto`（默认）把 `/Applications` 与 `/System/Applications` 下同一 `.app` 的辅助进程合并。
  - `cmd` 按可执行路径分组；应用包内的可执行文件会折叠到 `.app` 路径。
  - `none` 每个 PID 单独一行。
- **过滤。** `--filter` 用正则匹配完整命令行。配合 `--top all` 可列出所有匹配项。
- **精确模式。** 分组行默认把各进程的物理占用相加，共享内存可能被重复计算。`--precise` 会对多进程分组调用 `/usr/bin/footprint --noCategories`，使用去重后的 `Summary Footprint`。启用时排行榜标题会带 `(precise)`；与 `--rss` 同时使用时无效。
- **运行时长。** 分组行显示组内最老进程的运行时长。
- **PID 列。** 分组行最多显示两个 PID，后续用 `|...` 省略；`--group none` 显示单个 PID。

Shell 实现有一个可选快速路径：系统存在 `python3` 时，通过 `ctypes` 调用 `proc_pid_rusage`；不存在时回退到 `ps` RSS，`--precise` 仍可用 `footprint` 修正多进程分组。

## 6. 专家输出

`--expert` 会在压缩信息后追加：

```text
                                    acc-out     acc-in  acc-ratio            decompress pool-limit
  comp:                            940.4 Gi     2.4 Ti        38%                1.8 Ti    64.0 Gi

              page-in   page-out    swap-in   swap-out
  disk:        1.3 Ti     3.4 Gi    35.4 Gi    56.6 Gi

           pageable-I   reusable    cleaned                        cache-min free-target  free-want
  pageq:       3.0 Gi   190.5 Mi       0 Ki                           2.7 Gi    62.5 Mi          0

           shared-reg   realtime               reactiv     purged
  misc:        2.0 Gi     4.0 Mi                2.9 Ti   308.3 Gi

               tfault        cow  zero-fill
  faults:       1.3 G     34.1 M    828.7 M
```

- `comp` — `vm.compressor_*` 的字节级累计值，以及解压页数。
- `disk` — page-in/page-out/swap-in/swap-out 的累计大小。
- `pageq` — 来自 `vm.page_*` 与 `vm.vm_page_*` 的回收管线和水位线。
- `misc` — shared-region、realtime、reactivated、purged 的大小。
- `faults` — translation faults、copy-on-write、zero-filled 事件数。

这些行在适用时表示自启动以来的累计值，不是当前占用。

## 7. CSV/TSV 结构

每行包含 **21 个字段**，全部以 **KB** 为单位。

| # | 列 | 层 | 含义 |
|---|---|---|---|
| 1 | `used` | 逻辑 | 不易回收的占用 |
| 2 | `reusable` | 逻辑 | 可回收内存 |
| 3 | `wired` | 逻辑 | Wired 内存 |
| 4 | `compressed` | 逻辑 | 压缩器物理占用 |
| 5 | `app` | 逻辑 | 匿名内存减去 purgeable |
| 6 | `purgeable` | 逻辑 | 可清除内存 |
| 7 | `cache` | 逻辑 | 文件缓存 |
| 8 | `available` | 逻辑 | free + throttled |
| 9 | `vm-wired` | 物理 | 与 `wired` 相同 |
| 10 | `vm-compressed` | 物理 | 与 `compressed` 相同 |
| 11 | `vm-active` | 物理 | Active 页 |
| 12 | `vm-inactive` | 物理 | Inactive 页 |
| 13 | `vm-spec` | 物理 | Speculative 页 |
| 14 | `vm-free` | 物理 | Free 页 |
| 15 | `vm-throt` | 物理 | Throttled 页 |
| 16 | `swap-total` | Swap | Swap 总量 |
| 17 | `swap-used` | Swap | 已用 Swap |
| 18 | `swap-free` | Swap | 可用 Swap |
| 19 | `compress-stored` | 压缩 | 原始数据大小 |
| 20 | `compress-occupied` | 压缩 | 压缩器物理占用 |
| 21 | `compress-saved` | 压缩 | 原始大小减压缩占用 |

重要说明：

- 结构里**没有 `total` 与 `hardware` 列**。需要占比的消费方必须自行获取总内存。
- `vm-wired` 与 `vm-compressed` 刻意复制第 3、4 列，使物理层数据自成一块。
- 数值为十进制整数 KB，不带单位或千分位。
- 表头只在进程启动时输出一次，不是每行输出。

## 8. 示例

```sh
# 输出一次默认表格，包含前 10 个进程
./shell/free.sh

# 前 5 个进程，按应用包分组
./shell/free.sh top 5

# 所有 Chrome 相关进程，不分组
./shell/free.sh --top all --group none --filter 'Chrome'

# 使用 RSS，跳过 footprint
./shell/free.sh --top 10 --rss

# 对多进程分组去除共享内存重复计算
./shell/free.sh --top 10 --precise

# 只看专家计数器，不显示进程排行
./shell/free.sh --expert --top 0

# CSV 且不带表头
./shell/free.sh --csv --no-header

# 每 2 秒输出一次，共 5 次
./shell/free.sh -s 2 -c 5

# 把 CSV 流交给其他工具
./shell/free.sh --csv --no-header | awk -F, '{print $1, $2}'
```

```sh
# 构建根 Package
swift build -c release --product SwiftFreeCli

# 输出一次
.build/release/SwiftFreeCli

# 按命令分组，显示 20 行
.build/release/SwiftFreeCli --top 20 --group cmd

# 专家详情，不显示进程排行
.build/release/SwiftFreeCli --expert --top 0

# TSV，输出三次
.build/release/SwiftFreeCli --tsv -c 3
```

## 9. 颜色与 TTY 行为

| 行为 | Shell | Swift CLI |
|---|---|---|
| stdout 为 TTY 时着色 | 是 | 是 |
| 管道输出时着色 | 否 | 否 |
| 支持 `NO_COLOR` | 是，任意非空值关闭颜色 | 是，任意非空值关闭颜色 |

两个实现都支持用 `NO_COLOR=1` 强制纯文本，也会在 stdout 不是 TTY 时自动关闭颜色。

进程内存沿用上游阈值：低于 100 MiB 绿色，100–500 MiB 黄色，500 MiB–1 GiB 品红，≥ 1 GiB 粗体红色。

## 10. 错误与退出行为

### Shell

- `-h` 退出码 `0`。
- 非法的 `-s`/`-c`/`--top`/`--group` 或缺失参数值会向 stderr 输出错误并退出 `1`。
- 非法的 `--filter` 正则会向 stderr 输出错误并退出 `1`。
- 启用了 `set -e`，`sysctl` 等核心命令失败或解析失败可能以非零状态终止。
- 被打断的 `sleep` 退出码为 `130`。
- 可选 Python 快速路径在 `python3` 缺失或失败时回退到 RSS。

### Swift CLI

- `-h` 退出码 `0`。
- 非法的 `-s`/`-c`/`--top`/`--group` 会向 stderr 输出错误并退出 `1`。
- 非法的 `--filter` 正则会向 stderr 输出错误并退出 `1`。Shell 通过 `awk` 使用 POSIX ERE；Swift CLI 使用 ICU 正则，因此内联 `(?i)` 等写法仅在 CLI 中可用。
- `host_statistics64` 失败会触发 `fatalError`，进程异常终止。
- 没有自定义信号处理；`Ctrl-C` 使用系统默认行为。

## 11. Shell 与 Swift CLI 差异

| 方面 | Shell | Swift CLI |
|---|---|---|
| 数据采集 | `sysctl` + `vm_stat` 文本解析 | Mach + sysctl API |
| 进程内存 | 可选 Python 调用 `proc_pid_rusage`，否则 RSS | 直接调用 `proc_pid_rusage` |
| 人类可读格式化 | `bc` 做单位换算 | Swift 原生算术 |
| 过滤正则 | 通过 `awk` 使用 POSIX ERE | 通过 `String.range(of:)` 使用 ICU |
| 参数校验 | 对 `-s`/`-c`/`--top`/`--group` 严格 | 对 `-s`/`-c`/`--top`/`--group` 严格 |
| `NO_COLOR` | 支持 | 支持 |
| 平台 | 带标准工具的 macOS | macOS 15+ |
| 帮助文本 | `Usage: free.sh` | `Usage: SwiftFreeCli` |

两者共享相同的内存指标、进程分组规则、专家行与 CSV/TSV 结构。
