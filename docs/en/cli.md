# CLI Reference

SwiftFree ships two command-line implementations with the same interface:

- `shell/free.sh`
- Root package product `SwiftFreeCli`

Both print a human-readable table (including the upstream `x free` top-process view) by default and support flat CSV/TSV output. The table also exposes an optional expert mode with compressor, reclaim, and cumulative-I/O counters.

## 1. Usage

```sh
./shell/free.sh [options]
SwiftFreeCli [options]

./shell/free.sh top [N|all] [options]
SwiftFreeCli top [N|all] [options]
```

## 2. Options

| Option | Meaning |
|---|---|
| `--csv` | Emit one flat CSV line per snapshot |
| `--tsv` | Emit one flat TSV line per snapshot |
| `--no-header` | Suppress the header line in CSV/TSV output |
| `-s N`, `--seconds N` | Repeat every `N` seconds |
| `-c N`, `--count N` | Stop after `N` snapshots |
| `-n N`, `--top N` | Show the top `N` memory processes (default `10`; `0` hides the section; `all` shows every match) |
| `-g MODE`, `--group MODE` | Grouping strategy: `auto` (app bundle), `cmd` (executable path), or `none` |
| `-f REGEX`, `--filter REGEX` | Keep only processes whose command line matches the regular expression |
| `--rss` | Rank by `ps` RSS instead of `phys_footprint` |
| `-p`, `--precise` | For multi-process groups, call `footprint` to deduplicate shared memory |
| `-e`, `--expert` | Append compressor, reclaim, disk, misc, and fault rows to the table |
| `-h`, `--help` | Show usage and exit |

Notes:

- `top` is an alias for the default table with `--top`; `top 5` and `--top 5` are equivalent.
- If more than one format flag is given, the **last one wins**.
- Unknown arguments are ignored by both implementations.
- `--no-header` only affects CSV/TSV. The table always includes its own headings.
- `--top` and `--expert` only affect table output; CSV/TSV keep their fixed 21-column schema.
- Both implementations validate `-s`/`-c` (positive integers), `--top` (a non-negative integer or `all`), and `--group` (`auto`, `cmd`, or `none`); invalid or missing values print an error and exit with status `1`.

## 3. Loop behavior

| Input | Result |
|---|---|
| No `-s`, no `-c` | Print one snapshot and exit |
| `-c N` without `-s` | Print `N` snapshots, one second apart |
| `-s N` without `-c` | Print snapshots forever, every `N` seconds |
| `-s N -c M` | Print `M` snapshots, every `N` seconds |

For CSV/TSV, **only the first snapshot includes the header**. For the table format, each iteration prints a complete table, the optional expert rows, and the top-process list.

Interrupting with `Ctrl-C` terminates the process. In the shell version, an interrupted `sleep` exits with status `130`.

## 4. Table output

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

The table contains:

1. **Mem / Swap overview** — total, used, reusable; swap total/used/free.
2. **Detail (logic layer)** — hardware, wired, compressed, app, purgeable, cache, available.
3. **vm_stat (physical layer)** — raw active/inactive/spec/free/throt counters.
4. **Compression** — compressed, original, ratio, saved.
5. **Top processes** — the top-memory groups or PIDs.

See [Memory model](memory-model.md) for the meaning of each metric.

## 5. Top processes

The top section mirrors upstream `x free`:

- **Memory source.** By default it uses `phys_footprint` from `proc_pid_rusage`, which is the same measure Activity Monitor uses. `--rss` switches to the resident set size reported by `ps`, which double-counts shared memory.
- **Grouping.**
  - `auto` (default) merges helper processes into their `.app` bundle for apps under `/Applications` and `/System/Applications`.
  - `cmd` groups by executable path. Executables inside an app bundle collapse to the bundle path.
  - `none` shows one row per PID.
- **Filtering.** `--filter` matches a regular expression against the full command line. Use it with `--top all` to list every match.
- **Precise mode.** Grouped rows normally sum each process's physical footprint, so shared memory can be counted more than once. `--precise` calls `/usr/bin/footprint --noCategories` on multi-process groups and uses its deduplicated `Summary Footprint`. When active, the section heading ends with `(precise)`; it has no effect with `--rss`.
- **Elapsed.** A grouped row shows the elapsed time of its oldest process.
- **PID column.** Grouped rows show up to two PIDs followed by `|...`; `--group none` shows the single PID.

The shell implementation has an optional fast path: when `python3` is available it calls `proc_pid_rusage` through `ctypes`. If Python is unavailable, it falls back to `ps` RSS, and `--precise` can still refine multi-process groups with `footprint`.

## 6. Expert output

`--expert` appends these rows after the compression block:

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

- `comp` — byte-level `vm.compressor_*` accumulators plus decompressed pages.
- `disk` — cumulative page-in/page-out/swap-in/swap-out sizes.
- `pageq` — reclaim pipeline and watermarks from `vm.page_*` and `vm.vm_page_*`.
- `misc` — shared-region, realtime, reactivated, and purged sizes.
- `faults` — translation faults, copy-on-write, and zero-filled event counts.

These rows are cumulative since boot where applicable; they are not current usage.

## 7. CSV/TSV schema

Each row contains **21 fields**, all in **KB**.

| # | Column | Layer | Meaning |
|---|---|---|---|
| 1 | `used` | Logic | Non-reclaimable usage |
| 2 | `reusable` | Logic | Reclaimable memory |
| 3 | `wired` | Logic | Wired memory |
| 4 | `compressed` | Logic | Compressor physical usage |
| 5 | `app` | Logic | Anonymous memory minus purgeable |
| 6 | `purgeable` | Logic | Purgeable memory |
| 7 | `cache` | Logic | File-backed cache |
| 8 | `available` | Logic | Free + throttled |
| 9 | `vm-wired` | Physical | Duplicate of `wired` |
| 10 | `vm-compressed` | Physical | Duplicate of `compressed` |
| 11 | `vm-active` | Physical | Active pages |
| 12 | `vm-inactive` | Physical | Inactive pages |
| 13 | `vm-spec` | Physical | Speculative pages |
| 14 | `vm-free` | Physical | Free pages |
| 15 | `vm-throt` | Physical | Throttled pages |
| 16 | `swap-total` | Swap | Total swap |
| 17 | `swap-used` | Swap | Used swap |
| 18 | `swap-free` | Swap | Available swap |
| 19 | `compress-stored` | Compression | Original data size |
| 20 | `compress-occupied` | Compression | Physical compressor usage |
| 21 | `compress-saved` | Compression | Original minus compressed |

Important details:

- The schema has **no `total` and no `hardware` column**. Consumers that need percentages must obtain total memory separately.
- `vm-wired` and `vm-compressed` intentionally duplicate fields 3 and 4 so that the physical-layer block is self-contained.
- Values are decimal integers in KB; no units or thousands separators are added.
- The header is printed only once per process, not once per row.

## 8. Examples

```sh
# One table snapshot with the default top 10
./shell/free.sh

# Top 5 processes, grouped by app bundle
./shell/free.sh top 5

# Every Chrome-related process, ungrouped
./shell/free.sh --top all --group none --filter 'Chrome'

# Use RSS and skip footprint
./shell/free.sh --top 10 --rss

# Deduplicate shared memory across multi-process groups
./shell/free.sh --top 10 --precise

# Expert counters only, without the top section
./shell/free.sh --expert --top 0

# CSV without a header
./shell/free.sh --csv --no-header

# Five snapshots, two seconds apart
./shell/free.sh -s 2 -c 5

# Feed a CSV stream to another tool
./shell/free.sh --csv --no-header | awk -F, '{print $1, $2}'
```

```sh
# Build the root package
swift build -c release --product SwiftFreeCli

# One snapshot
.build/release/SwiftFreeCli

# Group by command and show 20 rows
.build/release/SwiftFreeCli --top 20 --group cmd

# Expert detail, no top section
.build/release/SwiftFreeCli --expert --top 0

# TSV, three snapshots
.build/release/SwiftFreeCli --tsv -c 3
```

## 9. Color and TTY behavior

| Behavior | Shell | Swift CLI |
|---|---|---|
| Color when stdout is a TTY | Yes | Yes |
| Color when piped | No | No |
| Honors `NO_COLOR` | Yes, any non-empty value disables color | Yes, any non-empty value disables color |

Both implementations honor `NO_COLOR=1` for forced plain output. They also disable color automatically when stdout is not a TTY.

Process memory uses the upstream thresholds: green below 100 MiB, yellow 100–500 MiB, magenta 500 MiB–1 GiB, and bold red at or above 1 GiB.

## 10. Errors and exit behavior

### Shell

- `-h` exits `0`.
- Invalid `-s`/`-c`/`--top`/`--group` values and missing option values print an error to stderr and exit `1`.
- Invalid `--filter` regular expressions print an error to stderr and exit `1`.
- `set -e` is enabled, so a failed core command such as `sysctl` or a parse failure can terminate the script with a non-zero status.
- Interrupted `sleep` exits with `130`.
- The optional Python fast path degrades to RSS if `python3` is missing or fails.

### Swift CLI

- `-h` exits `0`.
- Invalid `-s`/`-c`/`--top`/`--group` values print an error to stderr and exit `1`.
- Invalid `--filter` patterns print an error to stderr and exit `1`. The shell version uses POSIX ERE via `awk`; the Swift CLI uses ICU regex, so patterns such as inline `(?i)` flags are CLI-only.
- A failed `host_statistics64` call triggers `fatalError`, which terminates abnormally.
- No custom signal handling; `Ctrl-C` uses the default behavior.

## 11. Shell vs Swift CLI differences

| Area | Shell | Swift CLI |
|---|---|---|
| Acquisition | `sysctl` + `vm_stat` text parsing | Mach + sysctl APIs |
| Top process memory | `proc_pid_rusage` via optional Python, otherwise RSS | `proc_pid_rusage` directly |
| Human formatting | `bc` for unit conversion | Native Swift arithmetic |
| Filter regex | POSIX ERE via `awk` | ICU via `String.range(of:)` |
| Input validation | Strict for `-s`/`-c`/`--top`/`--group` | Strict for `-s`/`-c`/`--top`/`--group` |
| `NO_COLOR` | Supported | Supported |
| Platform | macOS with standard tools | macOS 15+ |
| Help text | `Usage: free.sh` | `Usage: SwiftFreeCli` |

Both versions share the same memory metrics, top-process grouping rules, expert rows, and CSV/TSV schema.
