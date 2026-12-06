# CLI 参考

SwiftFree 提供两个接口一致的命令行实现：

- `shell/free.sh`
- 根 Package 产品 `SwiftFreeCli`

两者默认输出人类可读表格，并支持扁平 CSV/TSV。

## 1. 用法

```sh
./shell/free.sh [--csv|--tsv] [--no-header] [-s N] [-c N]

SwiftFreeCli [--csv|--tsv] [--no-header] [-s N] [-c N]
```

## 2. 参数

| 参数 | 含义 |
|---|---|
| `--csv` | 每个快照输出一行扁平 CSV |
| `--tsv` | 每个快照输出一行扁平 TSV |
| `--no-header` | CSV/TSV 不输出表头 |
| `-s N`, `--seconds N` | 每 `N` 秒刷新一次 |
| `-c N`, `--count N` | 输出 `N` 次后退出 |
| `-h`, `--help` | 显示用法并退出 |

说明：

- 同时给出多个格式参数时，**最后一个生效**。
- 两个实现都会忽略未知参数。
- `--no-header` 只影响 CSV/TSV；Table 始终带自己的标题行。
- `-s` 和 `-c` 请使用正整数。Swift CLI 会校验并报错退出；Shell 不做严格校验。

## 3. 循环行为

| 输入 | 结果 |
|---|---|
| 无 `-s`、无 `-c` | 输出一次后退出 |
| `-c N` 不带 `-s` | 每秒输出一次，共 `N` 次 |
| `-s N` 不带 `-c` | 每 `N` 秒无限输出 |
| `-s N -c M` | 每 `N` 秒输出一次，共 `M` 次 |

CSV/TSV 模式下**只有第一次输出带表头**。Table 模式每次迭代都会输出完整表格。

按 `Ctrl-C` 可终止进程。Shell 版本中，被中断的 `sleep` 会以状态码 `130` 退出。

## 4. Table 输出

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
```

分为：

1. **Mem / Swap 概览** — total、used、reusable；Swap total/used/free。
2. **Detail（逻辑层）** — hardware、wired、compressed、app、purgeable、cache、available。
3. **vm_stat（物理层）** — active/inactive/spec/free/throt 原始计数器。
4. **压缩信息** — compressed、original、ratio、saved。

各指标含义见 [内存模型](memory-model.md)。

## 5. CSV/TSV 字段

每行包含 **21 个字段**，单位均为 **KB**。

| # | 字段 | 层级 | 含义 |
|---|---|---|---|
| 1 | `used` | 逻辑 | 不易回收的占用 |
| 2 | `reusable` | 逻辑 | 可回收内存 |
| 3 | `wired` | 逻辑 | Wired 内存 |
| 4 | `compressed` | 逻辑 | 压缩器物理占用 |
| 5 | `app` | 逻辑 | 匿名内存减去 purgeable |
| 6 | `purgeable` | 逻辑 | 可清除内存 |
| 7 | `cache` | 逻辑 | 文件缓存 |
| 8 | `available` | 逻辑 | free + throttled |
| 9 | `vm-wired` | 物理 | 与 `wired` 重复 |
| 10 | `vm-compressed` | 物理 | 与 `compressed` 重复 |
| 11 | `vm-active` | 物理 | 活跃页 |
| 12 | `vm-inactive` | 物理 | 非活跃页 |
| 13 | `vm-spec` | 物理 | 预读页 |
| 14 | `vm-free` | 物理 | 空闲页 |
| 15 | `vm-throt` | 物理 | 被节流页 |
| 16 | `swap-total` | Swap | Swap 总量 |
| 17 | `swap-used` | Swap | 已用 Swap |
| 18 | `swap-free` | Swap | 可用 Swap |
| 19 | `compress-stored` | 压缩 | 原始数据大小 |
| 20 | `compress-occupied` | 压缩 | 压缩器物理占用 |
| 21 | `compress-saved` | 压缩 | 原始大小减压缩后占用 |

注意：

- Schema **没有 `total` 和 `hardware` 字段**。需要占比的消费方必须自行获取总内存。
- `vm-wired` 和 `vm-compressed` 有意重复字段 3、4，使物理层字段块可以独立使用。
- 数值是十进制整数 KB，不带单位或千位分隔符。
- 表头每个进程只输出一次，而不是每行输出。

## 6. 示例

```sh
# 输出一次表格
./shell/free.sh

# CSV，不带表头
./shell/free.sh --csv --no-header

# 每 2 秒一次，共 5 次
./shell/free.sh -s 2 -c 5

# 把 CSV 流交给其他工具
./shell/free.sh --csv --no-header | awk -F, '{print $1, $2}'
```

```sh
# 构建根 Package 的 CLI 产品
swift build -c release --product SwiftFreeCli

# 输出一次
.build/release/SwiftFreeCli

# TSV，共 3 次
.build/release/SwiftFreeCli --tsv -c 3
```

## 7. 颜色与 TTY 行为

| 行为 | Shell | Swift CLI |
|---|---|---|
| stdout 是 TTY 时着色 | 是 | 是 |
| 通过管道输出时着色 | 否 | 否 |
| 支持 `NO_COLOR` | 支持，任意非空值禁用颜色 | 不支持 |

Shell 脚本中，`NO_COLOR=1 ./shell/free.sh` 是强制纯文本输出的可靠方式。Swift CLI 只要重定向 stdout 就会禁用颜色。

## 8. 错误与退出行为

### Shell

- `-h` 退出码为 `0`。
- 不严格校验缺失或非法的参数值。
- 启用了 `set -e`，因此 `sysctl` 等核心命令失败或解析失败可能导致脚本以非零状态退出。
- 被中断的 `sleep` 以 `130` 退出。

### Swift CLI

- `-h` 退出码为 `0`。
- `-s`/`-c` 非法时向 stderr 输出错误并退出 `1`。
- `host_statistics64` 失败会触发 `fatalError`，异常终止。
- 没有自定义信号处理；`Ctrl-C` 使用默认行为。

## 9. Shell 与 Swift CLI 的差异

| 方面 | Shell | Swift CLI |
|---|---|---|
| 采集方式 | `sysctl` + `vm_stat` 文本解析 | Mach + sysctl API |
| 人类格式化 | 使用 `bc` 做单位换算 | Swift 原生算术 |
| 参数校验 | 宽松 | 对 `-s`/`-c` 严格校验 |
| `NO_COLOR` | 支持 | 不支持 |
| 平台 | 带标准工具的 macOS | macOS 15+ |
| 帮助文本 | `Usage: free.sh` | `Usage: SwiftFreeCli` |

除此之外，两者共享相同的命令行契约和输出 schema。
