# CLI Reference

SwiftFree ships two command-line implementations with the same interface:

- `shell/free.sh`
- Root package product `SwiftFreeCli`

Both print a human-readable table by default and support flat CSV/TSV output.

## 1. Usage

```sh
./shell/free.sh [--csv|--tsv] [--no-header] [-s N] [-c N]

SwiftFreeCli [--csv|--tsv] [--no-header] [-s N] [-c N]
```

## 2. Options

| Option | Meaning |
|---|---|
| `--csv` | Emit one flat CSV line per snapshot |
| `--tsv` | Emit one flat TSV line per snapshot |
| `--no-header` | Suppress the header line in CSV/TSV output |
| `-s N`, `--seconds N` | Repeat every `N` seconds |
| `-c N`, `--count N` | Stop after `N` snapshots |
| `-h`, `--help` | Show usage and exit |

Notes:

- If more than one format flag is given, the **last one wins**.
- Unknown arguments are ignored by both implementations.
- `--no-header` only affects CSV/TSV. The table always includes its own headings.
- Use positive integers for `-s` and `-c`. The Swift CLI validates this and exits with an error; the shell script does not perform strict validation.

## 3. Loop behavior

| Input | Result |
|---|---|
| No `-s`, no `-c` | Print one snapshot and exit |
| `-c N` without `-s` | Print `N` snapshots, one second apart |
| `-s N` without `-c` | Print snapshots forever, every `N` seconds |
| `-s N -c M` | Print `M` snapshots, every `N` seconds |

For CSV/TSV, **only the first snapshot includes the header**. For the table format, each iteration prints a complete table.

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
```

The three sections are:

1. **Mem / Swap overview** — total, used, reusable; swap total/used/free.
2. **Detail (logic layer)** — hardware, wired, compressed, app, purgeable, cache, available.
3. **vm_stat (physical layer)** — raw active/inactive/spec/free/throt counters.
4. **Compression** — compressed, original, ratio, saved.

See [Memory model](memory-model.md) for the meaning of each metric.

## 5. CSV/TSV schema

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

## 6. Examples

```sh
# One table snapshot
./shell/free.sh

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

# TSV, three snapshots
.build/release/SwiftFreeCli --tsv -c 3
```

## 7. Color and TTY behavior

| Behavior | Shell | Swift CLI |
|---|---|---|
| Color when stdout is a TTY | Yes | Yes |
| Color when piped | No | No |
| Honors `NO_COLOR` | Yes, any non-empty value disables color | No |

For shell scripts, `NO_COLOR=1 ./shell/free.sh` is the reliable way to force plain output. For the Swift CLI, redirecting stdout is enough to disable color.

## 8. Errors and exit behavior

### Shell

- `-h` exits `0`.
- Invalid or missing option values are not strictly validated.
- `set -e` is enabled, so a failed core command such as `sysctl` or a parse failure can terminate the script with a non-zero status.
- Interrupted `sleep` exits with `130`.

### Swift CLI

- `-h` exits `0`.
- Invalid `-s`/`-c` values print an error to stderr and exit `1`.
- A failed `host_statistics64` call triggers `fatalError`, which terminates abnormally.
- No custom signal handling; `Ctrl-C` uses the default behavior.

## 9. Shell vs Swift CLI differences

| Area | Shell | Swift CLI |
|---|---|---|
| Acquisition | `sysctl` + `vm_stat` text parsing | Mach + sysctl APIs |
| Human formatting | `bc` for unit conversion | Native Swift arithmetic |
| Input validation | Loose | Strict for `-s`/`-c` |
| `NO_COLOR` | Supported | Not supported |
| Platform | macOS with standard tools | macOS 13+ |
| Help text | `Usage: free.sh` | `Usage: SwiftFreeCli` |

Both versions otherwise share the same command-line contract and output schema.
