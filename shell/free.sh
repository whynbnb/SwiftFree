#!/bin/sh
# free.sh — macOS memory usage display (Linux free-style)
# Standalone, no build step. Uses sysctl + vm_stat.
# Optional python3/footprint improve the process list.
# Usage: ./free.sh [--csv|--tsv] [--no-header] [-s N] [-c N]
#                  [--top N|all] [--group auto|cmd|none] [--filter REGEX]
#                  [--rss] [--precise] [--expert]

set -e

# ─── Color Setup ────────────────────────────────────────────
setup_colors() {
    if [ -t 1 ] && [ -z "$NO_COLOR" ]; then
        C_HDR="\033[1;37m"       # Bold white — headers
        C_HDR_OFF="\033[22;37m"  # Normal white
        C_KEY="\033[36m"         # Cyan — labels
        C_RED="\033[31m"         # Red
        C_RED_DIM="\033[2;31m"   # Dim red
        C_BOLD_RED="\033[1;31m" # Bold red
        C_GREEN="\033[32m"      # Green
        C_BOLD_GREEN="\033[1;32m" # Bold green
        C_DIM="\033[22;90m"     # Gray
        C_UNDERLINE="\033[4m"
        C_UNDERLINE_OFF="\033[24m"
        C_END="\033[0m"         # Reset
        C_COLOR=1
    else
        C_HDR="" C_HDR_OFF="" C_KEY="" C_RED="" C_RED_DIM=""
        C_BOLD_RED="" C_GREEN="" C_BOLD_GREEN="" C_DIM=""
        C_UNDERLINE="" C_UNDERLINE_OFF="" C_END=""
        C_COLOR=0
    fi
}

# ─── Human-Readable Formatting ─────────────────────────────
# Input: value in KB. Output: "N.N Xi" string.
fmt_human() {
    local kb=$1
    if [ "$kb" -ge 1073741824 ]; then
        printf "%.1f Ti" "$(echo "$kb / 1048576 / 1024" | bc -l)"
    elif [ "$kb" -ge 1048576 ]; then
        printf "%.1f Gi" "$(echo "$kb / 1048576" | bc -l)"
    elif [ "$kb" -ge 1024 ]; then
        printf "%.1f Mi" "$(echo "$kb / 1024" | bc -l)"
    else
        printf "%d Ki" "$kb"
    fi
}

# Input: raw event count. Output: "N.N X" string.
fmt_count() {
    local n=$1
    if [ "$n" -ge 1073741824 ]; then
        printf "%.1f G" "$(echo "$n / 1073741824" | bc -l)"
    elif [ "$n" -ge 1048576 ]; then
        printf "%.1f M" "$(echo "$n / 1048576" | bc -l)"
    elif [ "$n" -ge 1024 ]; then
        printf "%.1f K" "$(echo "$n / 1024" | bc -l)"
    else
        printf "%d" "$n"
    fi
}

# ─── Data Collection ───────────────────────────────────────
collect_memory() {
    # Page size and total memory from sysctl
    PAGE_SIZE=$(sysctl -n hw.pagesize)
    PAGE_KB=$((PAGE_SIZE / 1024))
    TOTAL_KB=$(($(sysctl -n hw.memsize) / 1024))
    USABLE_KB=$(($(sysctl -n hw.memsize_usable 2>/dev/null || echo 0) / 1024))

    # Parse vm_stat output
    local vmstat
    vmstat=$(vm_stat 2>/dev/null)

    parse_pages() { echo "$vmstat" | grep "$1" | awk '{print $NF}' | tr -d '.'; }

    PAGES_FREE=$(parse_pages "Pages free")
    PAGES_ACTIVE=$(parse_pages "Pages active")
    PAGES_INACTIVE=$(parse_pages "Pages inactive")
    PAGES_WIRED=$(parse_pages "Pages wired down")
    PAGES_PURGEABLE=$(parse_pages "Pages purgeable")
    PAGES_SPECULATIVE=$(parse_pages "Pages speculative")
    PAGES_THROTTLED=$(parse_pages "Pages throttled")
    PAGES_FILEBACKED=$(parse_pages "File-backed pages")
    PAGES_ANONYMOUS=$(parse_pages "Anonymous pages")
    PAGES_COMP_STORED=$(parse_pages "Pages stored in compressor")
    PAGES_COMP_OCCUPIED=$(parse_pages "Pages occupied by compressor")
    PAGES_REACTIVATED=$(parse_pages "Pages reactivated")
    PAGES_PURGED=$(parse_pages "Pages purged")

    DECOMPRESSIONS=$(echo "$vmstat" | awk '/^Decompressions:/ {gsub(/\./,"",$NF); print $NF}')
    PAGEINS=$(echo "$vmstat" | awk '/^Pageins:/ {gsub(/\./,"",$NF); print $NF}')
    PAGEOUTS=$(echo "$vmstat" | awk '/^Pageouts:/ {gsub(/\./,"",$NF); print $NF}')
    SWAPINS=$(echo "$vmstat" | awk '/^Swapins:/ {gsub(/\./,"",$NF); print $NF}')
    SWAPOUTS=$(echo "$vmstat" | awk '/^Swapouts:/ {gsub(/\./,"",$NF); print $NF}')
    TFAULTS=$(echo "$vmstat" | awk '/^"Translation faults":/ {gsub(/\./,"",$NF); print $NF}')
    COW=$(echo "$vmstat" | awk '/^Pages copy-on-write:/ {gsub(/\./,"",$NF); print $NF}')
    ZERO_FILLED=$(echo "$vmstat" | awk '/^Pages zero filled:/ {gsub(/\./,"",$NF); print $NF}')

    : "${PAGES_REACTIVATED:=0}" "${PAGES_PURGED:=0}" "${DECOMPRESSIONS:=0}"
    : "${PAGEINS:=0}" "${PAGEOUTS:=0}" "${SWAPINS:=0}" "${SWAPOUTS:=0}"
    : "${TFAULTS:=0}" "${COW:=0}" "${ZERO_FILLED:=0}"

    # Convert pages → KB
    FREE_KB=$((PAGES_FREE * PAGE_KB))
    ACTIVE_KB=$((PAGES_ACTIVE * PAGE_KB))
    INACTIVE_KB=$((PAGES_INACTIVE * PAGE_KB))
    WIRED_KB=$((PAGES_WIRED * PAGE_KB))
    PURGEABLE_KB=$((PAGES_PURGEABLE * PAGE_KB))
    SPECULATIVE_KB=$((PAGES_SPECULATIVE * PAGE_KB))
    THROTTLED_KB=$((PAGES_THROTTLED * PAGE_KB))
    FILEBACKED_KB=$((PAGES_FILEBACKED * PAGE_KB))
    ANONYMOUS_KB=$((PAGES_ANONYMOUS * PAGE_KB))
    COMP_STORED_KB=$((PAGES_COMP_STORED * PAGE_KB))
    COMP_OCCUPIED_KB=$((PAGES_COMP_OCCUPIED * PAGE_KB))
    REACTIVATED_KB=$((PAGES_REACTIVATED * PAGE_KB))
    PURGED_KB=$((PAGES_PURGED * PAGE_KB))

    # Logical categories
    HARDWARE_KB=0
    if [ "$USABLE_KB" -gt 0 ] && [ "$TOTAL_KB" -gt "$USABLE_KB" ]; then
        HARDWARE_KB=$((TOTAL_KB - USABLE_KB))
    fi
    KERNEL_KB=$WIRED_KB
    COMPRESSED_KB=$COMP_OCCUPIED_KB
    APP_KB=$((ANONYMOUS_KB - PURGEABLE_KB))
    if [ "$APP_KB" -lt 0 ]; then APP_KB=0; fi
    CACHE_KB=$FILEBACKED_KB
    AVAILABLE_KB=$((FREE_KB + THROTTLED_KB))
    REUSABLE_KB=$((PURGEABLE_KB + CACHE_KB + AVAILABLE_KB))
    USED_KB=$((TOTAL_KB - REUSABLE_KB))
    if [ "$USED_KB" -lt 0 ]; then USED_KB=0; fi

    # Compression
    COMP_SAVED_KB=$((COMP_STORED_KB - COMP_OCCUPIED_KB))
    if [ "$COMP_SAVED_KB" -lt 0 ]; then COMP_SAVED_KB=0; fi
    if [ "$COMP_STORED_KB" -gt 0 ]; then
        COMP_RATIO=$((COMP_OCCUPIED_KB * 100 / COMP_STORED_KB))
    else
        COMP_RATIO=0
    fi

    # Expert-level compressor, reclaim, and I/O counters
    COMP_INPUT_KB=$(($(sysctl -n vm.compressor_input_bytes 2>/dev/null || echo 0) / 1024))
    COMP_OUTPUT_KB=$(($(sysctl -n vm.compressor_compressed_bytes 2>/dev/null || echo 0) / 1024))
    COMP_POOL_KB=$(($(sysctl -n vm.compressor_pool_size 2>/dev/null || echo 0) / 1024))
    if [ "$COMP_INPUT_KB" -gt 0 ]; then
        COMP_ACC_RATIO=$((COMP_OUTPUT_KB * 100 / COMP_INPUT_KB))
    else
        COMP_ACC_RATIO=0
    fi
    DECOMPRESSED_KB=$((DECOMPRESSIONS * PAGE_KB))
    PAGEIN_KB=$((PAGEINS * PAGE_KB))
    PAGEOUT_KB=$((PAGEOUTS * PAGE_KB))
    SWAPIN_KB=$((SWAPINS * PAGE_KB))
    SWAPOUT_KB=$((SWAPOUTS * PAGE_KB))

    PAGEABLE_INT_KB=$(($(sysctl -n vm.page_pageable_internal_count 2>/dev/null || echo 0) * PAGE_KB))
    REUSABLE_PAGES_KB=$(($(sysctl -n vm.page_reusable_count 2>/dev/null || echo 0) * PAGE_KB))
    REALTIME_KB=$(($(sysctl -n vm.page_realtime_count 2>/dev/null || echo 0) * PAGE_KB))
    SHARED_REGION_KB=$(($(sysctl -n vm.page_shared_region_count 2>/dev/null || echo 0) * PAGE_KB))
    CLEANED_KB=$(($(sysctl -n vm.page_cleaned_count 2>/dev/null || echo 0) * PAGE_KB))
    FREE_WANTED=$(sysctl -n vm.page_free_wanted 2>/dev/null || echo 0)
    FREE_TARGET_KB=$(($(sysctl -n vm.vm_page_free_target 2>/dev/null || echo 0) * PAGE_KB))
    CACHE_MIN_KB=$(($(sysctl -n vm.vm_page_filecache_min 2>/dev/null || echo 0) * PAGE_KB))

    # Swap from sysctl
    local swap_line
    swap_line=$(sysctl vm.swapusage 2>/dev/null | sed 's/.*: //')
    parse_swap_field() {
        echo "$swap_line" | grep -oE "$1 = [0-9.]+(K|M|G|T)" | awk '{
            val = $3
            n = substr(val, 1, length(val)-1)
            u = substr(val, length(val))
            if (u=="K") print int(n)
            else if (u=="M") print int(n*1024)
            else if (u=="G") print int(n*1024*1024)
            else if (u=="T") print int(n*1024*1024*1024)
        }'
    }
    SWAP_TOTAL_KB=$(parse_swap_field "total")
    SWAP_USED_KB=$(parse_swap_field "used")
    SWAP_FREE_KB=$(parse_swap_field "free")
    : "${SWAP_TOTAL_KB:=0}" "${SWAP_USED_KB:=0}" "${SWAP_FREE_KB:=0}"
}

# ─── Output: Table ─────────────────────────────────────────
print_table() {
    echo ""

    # Row 1: Header
    printf "  ${C_HDR_OFF}%-8s %10s %10s %10s %10s %10s %10s${C_END}\n" \
        "" "total" "used" "reusable" "" "" ""

    # Row 2: Mem
    printf "  ${C_KEY}%-8s${C_END} ${C_HDR}%10s${C_END} ${C_BOLD_RED}%10s${C_END} ${C_BOLD_GREEN}%10s${C_END}${C_DIM} (=purgeable + cache + available)${C_END}\n" \
        "Mem:" "$(fmt_human $TOTAL_KB)" "$(fmt_human $USED_KB)" "$(fmt_human $REUSABLE_KB)"

    # Row 3: Swap
    printf "  ${C_KEY}%-8s${C_END} %10s %10s %10s\n" \
        "Swap:" "$(fmt_human $SWAP_TOTAL_KB)" "$(fmt_human $SWAP_USED_KB)" "$(fmt_human $SWAP_FREE_KB)"

    echo ""

    # Detail layer header
    echo ""
    printf "  ${C_DIM}%-8s %10s %10s %10s ${C_UNDERLINE}%10s${C_UNDERLINE_OFF} ${C_UNDERLINE}%10s${C_UNDERLINE_OFF} ${C_UNDERLINE}%10s${C_UNDERLINE_OFF} %10s${C_END}\n" \
        "" "hardware" "wired" "compressed" "app" "purgeable" "cache" "available"

    # Detail layer values
    printf "  ${C_KEY}%-8s${C_END} ${C_RED_DIM}%10s${C_END} ${C_RED}%10s${C_END} ${C_RED}%10s${C_END} ${C_RED}%10s${C_END} ${C_GREEN}%10s${C_END} ${C_GREEN}%10s${C_END} ${C_GREEN}%10s${C_END}${C_DIM} (=free + throt)${C_END}\n" \
        "Detail:" "$(fmt_human $HARDWARE_KB)" "$(fmt_human $KERNEL_KB)" "$(fmt_human $COMPRESSED_KB)" \
        "$(fmt_human $APP_KB)" "$(fmt_human $PURGEABLE_KB)" "$(fmt_human $CACHE_KB)" "$(fmt_human $AVAILABLE_KB)"

    # vm_stat layer header
    echo ""
    printf "  ${C_DIM}%-8s %10s %10s %10s ${C_UNDERLINE}%10s${C_UNDERLINE_OFF} ${C_UNDERLINE}%10s${C_UNDERLINE_OFF} ${C_UNDERLINE}%10s${C_UNDERLINE_OFF} %10s %10s${C_END}\n" \
        "" "hardware" "wired" "compressed" "active" "inactive" "spec" "free" "throt"

    # vm_stat layer values
    printf "  ${C_DIM}%-8s %10s %10s %10s %10s %10s %10s${C_END} ${C_GREEN}%10s${C_END} ${C_GREEN}%10s${C_END}\n" \
        "vm_stat" "$(fmt_human $HARDWARE_KB)" "$(fmt_human $WIRED_KB)" "$(fmt_human $COMP_OCCUPIED_KB)" \
        "$(fmt_human $ACTIVE_KB)" "$(fmt_human $INACTIVE_KB)" "$(fmt_human $SPECULATIVE_KB)" \
        "$(fmt_human $FREE_KB)" "$(fmt_human $THROTTLED_KB)"

    # Compression info
    printf "  ${C_DIM}%-8s %10s %10s %10s %10s %10s %10s %10s${C_END}\n" \
        "" "" "" "compressed" "original" "ratio" "saved" ""
    printf "  ${C_DIM}%-8s %10s %10s %10s %10s %10s %10s %10s${C_END}\n" \
        "" "" "" "$(fmt_human $COMP_OCCUPIED_KB)" "$(fmt_human $COMP_STORED_KB)" \
        "${COMP_RATIO}%" "$(fmt_human $COMP_SAVED_KB)" ""

    echo ""
}

# ─── Output: Expert ────────────────────────────────────────
print_expert() {
    printf "  ${C_DIM}%-8s %10s %10s %10s %10s %10s %10s %10s %10s${C_END}\n" \
        "" "" "" "acc-out" "acc-in" "acc-ratio" "" "decompress" "pool-limit"
    printf "  ${C_KEY}%-8s${C_END} ${C_DIM}%10s %10s %10s %10s %10s %10s %10s %10s${C_END}\n" \
        "comp:" "" "" "$(fmt_human $COMP_OUTPUT_KB)" "$(fmt_human $COMP_INPUT_KB)" \
        "${COMP_ACC_RATIO}%" "" "$(fmt_human $DECOMPRESSED_KB)" "$(fmt_human $COMP_POOL_KB)"

    echo ""
    printf "  ${C_DIM}%-8s %10s %10s %10s %10s${C_END}\n" \
        "" "page-in" "page-out" "swap-in" "swap-out"
    printf "  ${C_KEY}%-8s${C_END} ${C_DIM}%10s %10s %10s %10s${C_END}\n" \
        "disk:" "$(fmt_human $PAGEIN_KB)" "$(fmt_human $PAGEOUT_KB)" \
        "$(fmt_human $SWAPIN_KB)" "$(fmt_human $SWAPOUT_KB)"

    echo ""
    printf "  ${C_DIM}%-8s %10s %10s %10s %10s %10s %10s %10s %10s${C_END}\n" \
        "" "pageable-I" "reusable" "cleaned" "" "" "cache-min" "free-target" "free-want"
    printf "  ${C_KEY}%-8s${C_END} ${C_DIM}%10s %10s %10s %10s %10s %10s %10s %10s${C_END}\n" \
        "pageq:" "$(fmt_human $PAGEABLE_INT_KB)" "$(fmt_human $REUSABLE_PAGES_KB)" \
        "$(fmt_human $CLEANED_KB)" "" "" "$(fmt_human $CACHE_MIN_KB)" \
        "$(fmt_human $FREE_TARGET_KB)" "$FREE_WANTED"

    echo ""
    printf "  ${C_DIM}%-8s %10s %10s %10s %10s %10s${C_END}\n" \
        "" "shared-reg" "realtime" "" "reactiv" "purged"
    printf "  ${C_KEY}%-8s${C_END} ${C_DIM}%10s %10s %10s %10s %10s${C_END}\n" \
        "misc:" "$(fmt_human $SHARED_REGION_KB)" "$(fmt_human $REALTIME_KB)" "" \
        "$(fmt_human $REACTIVATED_KB)" "$(fmt_human $PURGED_KB)"

    echo ""
    printf "  ${C_DIM}%-8s %10s %10s %10s${C_END}\n" \
        "" "tfault" "cow" "zero-fill"
    printf "  ${C_KEY}%-8s${C_END} ${C_DIM}%10s %10s %10s${C_END}\n" \
        "faults:" "$(fmt_count $TFAULTS)" "$(fmt_count $COW)" "$(fmt_count $ZERO_FILLED)"
}

# ─── Output: Top Processes ─────────────────────────────────
print_top() {
    local top_n="$1" group="$2" filter="$3" use_rss="$4" precise="$5"
    [ "$top_n" -eq 0 ] && return 0

    local ps_data have_fp=0
    if [ "$use_rss" -eq 0 ] && command -v python3 >/dev/null 2>&1; then
        # Optional fast path: read phys_footprint through proc_pid_rusage.
        # This mirrors upstream x free and keeps the default snapshot fast.
        ps_data=$(ps ax -o pid=,etime=,rss=,command= 2>/dev/null | python3 -c '
import sys, ctypes, ctypes.util, struct
try:
    libproc = ctypes.CDLL(ctypes.util.find_library("libproc"))
except Exception:
    libproc = None
for line in sys.stdin:
    parts = line.strip().split(None, 3)
    if len(parts) < 4:
        continue
    pid, etime, rss, cmd = parts
    mem = int(rss)
    if libproc is not None:
        try:
            buf = ctypes.create_string_buffer(1024)
            if libproc.proc_pid_rusage(int(pid), 4, buf) == 0:
                vals = struct.unpack_from("<128Q", buf.raw)
                if vals[9] > 0:
                    mem = vals[9] // 1024
        except Exception:
            pass
    print(pid, etime, mem, cmd)
' 2>/dev/null) || ps_data=""
        if [ -n "$ps_data" ]; then
            have_fp=1
        fi
    fi

    if [ -z "$ps_data" ]; then
        ps_data=$(ps ax -o pid=,etime=,rss=,command= 2>/dev/null) || return 0
    fi
    [ -z "$ps_data" ] && return 0

    printf '%s\n' "$ps_data" | awk \
        -v top_n="$top_n" \
        -v group="$group" \
        -v filter="$filter" \
        -v use_rss="$use_rss" \
        -v precise="$precise" \
        -v have_fp="$have_fp" \
        -v color="$C_COLOR" '
    BEGIN {
        if (color == 1) {
            C_DIM = "\033[22;90m"; C_END = "\033[0m"
            C_UL = "\033[4m"; C_ULOFF = "\033[24m"
            C_BOLDRED = "\033[1;31m"; C_MAG = "\033[35m"
            C_YEL = "\033[33m"; C_GRN = "\033[32m"
        }
    }
    {
        pid = $1 + 0
        etime = $2
        rss = $3 + 0
        cmd = $4
        for (i = 5; i <= NF; i++) cmd = cmd " " $i
        if (cmd == "") next
        if (filter != "" && cmd !~ filter) next
        total++
        item_pid[total] = pid
        item_etime[total] = etime
        item_rss[total] = rss
        item_cmd[total] = cmd
    }
    END {
        if (total == 0) exit

        if (group == "none") {
            sort_items()
            if (top_n > 0 && top_n < total) limit = top_n * 2
            else limit = total
            if (use_rss == 0 && have_fp == 0 && precise == 1) {
                for (i = 1; i <= limit; i++) {
                    fp = footprint_for_pids(item_pid[i])
                    if (fp > 0) item_rss[i] = fp
                }
                sort_items()
            }
            if (top_n > 0 && top_n < total) total = top_n
            print_top_ungrouped()
        } else {
            for (i = 1; i <= total; i++) {
                key = group_key(item_cmd[i])
                if (!(key in g_mem)) {
                    g_mem[key] = 0
                    g_count[key] = 0
                    g_etime[key] = item_etime[i]
                    g_pids[key] = ""
                    g_display[key] = group_display(item_cmd[i])
                }
                g_mem[key] += item_rss[i]
                g_count[key]++
                if (etime_to_secs(item_etime[i]) > etime_to_secs(g_etime[key]))
                    g_etime[key] = item_etime[i]
                g_pids[key] = (g_pids[key] == "") ? item_pid[i] : g_pids[key] "|" item_pid[i]
            }
            collect_groups()
            sort_groups()
            if (m > 0) {
                if (top_n > 0 && top_n < m) limit = top_n * 2
                else limit = m
                if (use_rss == 0 && (have_fp == 0 || precise == 1)) {
                    for (i = 1; i <= limit; i++) {
                        if (s_count[i] > 1 || have_fp == 0) {
                            fp = footprint_for_pids(s_pids[i])
                            if (fp > 0) s_mem[i] = fp
                        }
                    }
                    sort_groups()
                }
            }
            if (top_n > 0 && top_n < m) m = top_n
            print_top_grouped()
        }
    }
    function sort_items(   i, j, t) {
        for (i = 1; i <= total; i++)
            for (j = i + 1; j <= total; j++)
                if (item_rss[j] > item_rss[i]) {
                    t = item_rss[i]; item_rss[i] = item_rss[j]; item_rss[j] = t
                    t = item_pid[i]; item_pid[i] = item_pid[j]; item_pid[j] = t
                    t = item_etime[i]; item_etime[i] = item_etime[j]; item_etime[j] = t
                    t = item_cmd[i]; item_cmd[i] = item_cmd[j]; item_cmd[j] = t
                }
    }
    function collect_groups(   k, i) {
        m = 0
        for (k in g_mem) {
            m++
            s_mem[m] = g_mem[k]
            s_count[m] = g_count[k]
            s_etime[m] = g_etime[k]
            s_pids[m] = g_pids[k]
            s_display[m] = g_display[k]
        }
    }
    function sort_groups(   i, j, t) {
        for (i = 1; i <= m; i++)
            for (j = i + 1; j <= m; j++)
                if (s_mem[j] > s_mem[i]) {
                    t = s_mem[i]; s_mem[i] = s_mem[j]; s_mem[j] = t
                    t = s_count[i]; s_count[i] = s_count[j]; s_count[j] = t
                    t = s_etime[i]; s_etime[i] = s_etime[j]; s_etime[j] = t
                    t = s_pids[i]; s_pids[i] = s_pids[j]; s_pids[j] = t
                    t = s_display[i]; s_display[i] = s_display[j]; s_display[j] = t
                }
    }
    function exe_path(cmd,   parts, n) {
        if (match(cmd, /\.app\//)) {
            key = cmd
            sub(/\.app\/.*/, ".app", key)
            return key
        }
        n = split(cmd, parts, " ")
        return parts[1]
    }
    function group_key(cmd) {
        if (group == "cmd") return exe_path(cmd)
        if (match(cmd, /^\/(System\/)?Applications\//) && match(cmd, /\.app\//)) {
            key = cmd
            sub(/\.app\/.*/, ".app", key)
            return key
        }
        return exe_path(cmd)
    }
    function group_display(cmd,   key, prefix) {
        if (group == "cmd") return exe_path(cmd)
        if (group == "auto" && match(cmd, /^\/(System\/)?Applications\//) && match(cmd, /\.app\//)) {
            prefix = "/Applications/"
            if (match(cmd, /^\/System\//)) prefix = "/System/Applications/"
            key = cmd
            sub(/^\/(System\/)?Applications\//, "", key)
            sub(/\.app\/.*/, ".app", key)
            return prefix key
        }
        return exe_path(cmd)
    }
    function etime_to_secs(s,   parts, n, secs, dash) {
        secs = 0
        if (index(s, "-") > 0 && match(s, /^[0-9]+-/)) {
            n = split(s, dash, "-")
            secs = dash[1] * 86400
            s = dash[2]
        }
        n = split(s, parts, ":")
        if (n == 2) secs += parts[1] * 60 + parts[2]
        else if (n == 3) secs += parts[1] * 3600 + parts[2] * 60 + parts[3]
        else secs += s + 0
        return secs
    }
    function footprint_for_pids(pids_str,   cmd, line, value) {
        pids = pids_str
        gsub(/\|/, " ", pids)
        if (pids !~ /^[0-9 ]+$/) return 0
        cmd = "/usr/bin/footprint --noCategories " pids " 2>/dev/null"
        value = 0
        while ((cmd | getline line) > 0) {
            if (line ~ /Footprint:/) {
                sub(/.*Footprint:[ ]*/, "", line)
                value = parse_footprint(line)
            }
        }
        close(cmd)
        return value
    }
    function parse_footprint(s,   parts, n, val, unit) {
        sub(/ *\(.*/, "", s)
        n = split(s, parts, " ")
        if (n < 1) return 0
        val = parts[1] + 0
        unit = (n > 1) ? parts[2] : "KB"
        if (unit == "GB") return int(val * 1048576)
        if (unit == "MB") return int(val * 1024)
        return int(val)
    }
    function fmt(kb,   val, unit) {
        if (kb >= 1073741824) { val = kb / 1048576 / 1024; unit = "Ti" }
        else if (kb >= 1048576) { val = kb / 1048576; unit = "Gi" }
        else if (kb >= 1024) { val = kb / 1024; unit = "Mi" }
        else { val = kb; unit = "Ki" }
        if (unit == "Ki") return sprintf("%.0f %s", val, unit)
        return sprintf("%.1f %s", val, unit)
    }
    function mem_color(kb,   mb) {
        if (color != 1) return ""
        mb = kb / 1024
        if (mb >= 1024) return C_BOLDRED
        if (mb >= 500) return C_MAG
        if (mb >= 100) return C_YEL
        return C_GRN
    }
    function precise_suffix() {
        return (use_rss == 0 && precise == 1) ? " (precise)" : ""
    }
    function fmt_pids(pids_str,   arr, n, out, shown, i) {
        n = split(pids_str, arr, "|")
        out = ""
        shown = (n > 2) ? 2 : n
        for (i = 1; i <= shown; i++) out = (out == "") ? arr[i] : out "|" arr[i]
        if (n > 2) out = out "|..."
        return out
    }
    function print_top_ungrouped(   i, label, color) {
        label = (use_rss == 1 || (have_fp == 0 && precise == 0)) ? "RSS" : "MEM"
        print ""
        printf("  %sTop %d processes by %s (ungrouped)%s%s\n", C_UL, total, label, precise_suffix(), C_ULOFF)
        print ""
        printf("  %s%10s  %11s  %6s  %s%s\n", C_DIM, label, "ELAPSED", "PID", "COMMAND", C_END)
        for (i = 1; i <= total; i++) {
            color = mem_color(item_rss[i])
            printf("  %s%10s%s  %11s  %6d  %s%s%s\n",
                color, fmt(item_rss[i]), C_END, item_etime[i], item_pid[i],
                C_DIM, item_cmd[i], C_END)
        }
        print ""
    }
    function print_top_grouped(   i, label, color) {
        label = (use_rss == 1) ? "RSS" : "MEM"
        print ""
        printf("  %sTop %d processes by %s with --group %s%s%s\n", C_UL, m, label, group, precise_suffix(), C_ULOFF)
        print ""
        printf("  %s%10s  %11s  %5s  %-20s  %s%s\n", C_DIM, label, "ELAPSED", "CNT", "PID", "COMMAND", C_END)
        for (i = 1; i <= m; i++) {
            color = mem_color(s_mem[i])
            printf("  %s%10s%s  %11s  %5d  %-20s  %s%s%s\n",
                color, fmt(s_mem[i]), C_END, s_etime[i], s_count[i],
                fmt_pids(s_pids[i]), C_DIM, s_display[i], C_END)
        }
        print ""
    }
    '
}

# ─── Output: CSV ───────────────────────────────────────────
print_csv() {
    local show_header=$1
    if [ "$show_header" -eq 1 ]; then
        echo "used,reusable,wired,compressed,app,purgeable,cache,available,vm-wired,vm-compressed,vm-active,vm-inactive,vm-spec,vm-free,vm-throt,swap-total,swap-used,swap-free,compress-stored,compress-occupied,compress-saved"
    fi
    printf "%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n" \
        "$USED_KB" "$REUSABLE_KB" "$WIRED_KB" "$COMP_OCCUPIED_KB" "$APP_KB" \
        "$PURGEABLE_KB" "$CACHE_KB" "$AVAILABLE_KB" "$WIRED_KB" "$COMP_OCCUPIED_KB" \
        "$ACTIVE_KB" "$INACTIVE_KB" "$SPECULATIVE_KB" "$FREE_KB" "$THROTTLED_KB" \
        "$SWAP_TOTAL_KB" "$SWAP_USED_KB" "$SWAP_FREE_KB" \
        "$COMP_STORED_KB" "$COMP_OCCUPIED_KB" "$COMP_SAVED_KB"
}

# ─── Output: TSV ───────────────────────────────────────────
print_tsv() {
    local show_header=$1
    if [ "$show_header" -eq 1 ]; then
        printf "used\treusable\twired\tcompressed\tapp\tpurgeable\tcache\tavailable\tvm-wired\tvm-compressed\tvm-active\tvm-inactive\tvm-spec\tvm-free\tvm-throt\tswap-total\tswap-used\tswap-free\tcompress-stored\tcompress-occupied\tcompress-saved\n"
    fi
    printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n" \
        "$USED_KB" "$REUSABLE_KB" "$WIRED_KB" "$COMP_OCCUPIED_KB" "$APP_KB" \
        "$PURGEABLE_KB" "$CACHE_KB" "$AVAILABLE_KB" "$WIRED_KB" "$COMP_OCCUPIED_KB" \
        "$ACTIVE_KB" "$INACTIVE_KB" "$SPECULATIVE_KB" "$FREE_KB" "$THROTTLED_KB" \
        "$SWAP_TOTAL_KB" "$SWAP_USED_KB" "$SWAP_FREE_KB" \
        "$COMP_STORED_KB" "$COMP_OCCUPIED_KB" "$COMP_SAVED_KB"
}

# ─── Argument Parsing ──────────────────────────────────────
format="table"
header=1
seconds=0
count=0
top_n=10
group="auto"
filter=""
use_rss=0
precise=0
expert=0

is_positive_int() {
    case "$1" in
        ''|*[!0-9]*) return 1 ;;
    esac
    [ "$1" -gt 0 ]
}

is_nonnegative_int() {
    case "$1" in
        ''|*[!0-9]*) return 1 ;;
    esac
    return 0
}

case "${1:-}" in
    top)
        shift
        if [ $# -gt 0 ]; then
            case "$1" in
                all) top_n=999999; shift ;;
                *[!0-9]*) ;;
                *) top_n="$1"; shift ;;
            esac
        fi
        ;;
esac

while [ $# -gt 0 ]; do
    case "$1" in
        --csv)       format="csv";  shift ;;
        --tsv)       format="tsv";  shift ;;
        --no-header) header=0;      shift ;;
        -s|--seconds)
            if [ $# -lt 2 ] || ! is_positive_int "$2"; then
                echo "Error: -s requires a positive integer" >&2
                exit 1
            fi
            seconds="$2"; shift 2 ;;
        -c|--count)
            if [ $# -lt 2 ] || ! is_positive_int "$2"; then
                echo "Error: -c requires a positive integer" >&2
                exit 1
            fi
            count="$2"; shift 2 ;;
        -n|--top)
            if [ $# -lt 2 ]; then
                echo "Error: --top requires a non-negative integer or 'all'" >&2
                exit 1
            fi
            if [ "$2" = "all" ]; then
                top_n=999999
            elif is_nonnegative_int "$2"; then
                top_n="$2"
            else
                echo "Error: --top requires a non-negative integer or 'all'" >&2
                exit 1
            fi
            shift 2 ;;
        -g|--group)
            if [ $# -lt 2 ]; then
                echo "Error: --group requires auto, cmd, or none" >&2
                exit 1
            fi
            case "$2" in
                auto|cmd|none) group="$2" ;;
                *)
                    echo "Error: --group requires auto, cmd, or none" >&2
                    exit 1 ;;
            esac
            shift 2 ;;
        -f|--filter)
            if [ $# -lt 2 ]; then
                echo "Error: --filter requires a regular expression" >&2
                exit 1
            fi
            filter="$2"; shift 2 ;;
        --rss)       use_rss=1;    shift ;;
        -p|--precise) precise=1;   shift ;;
        -e|--expert) expert=1;     shift ;;
        -h|--help)
            echo "Usage: free.sh [--csv|--tsv] [--no-header] [-s N] [-c N]"
            echo "       free.sh top [N|all] [--group MODE] [--filter REGEX] [--rss] [--precise]"
            echo "                [--top N|all] [--group auto|cmd|none] [--filter REGEX]"
            echo "                [--rss] [--precise] [--expert]"
            echo "  --csv           CSV output (flat, single line)"
            echo "  --tsv           TSV output (flat, single line)"
            echo "  --no-header     Suppress header in CSV/TSV"
            echo "  -s, --seconds N Repeat every N seconds"
            echo "  -c, --count N   Repeat N times then exit"
            echo "  -n, --top N     Top N processes by memory (default 10, 0 hides, all shows every match)"
            echo "  -g, --group M   Grouping: auto (app bundle), cmd (executable), none"
            echo "  -f, --filter R  Keep processes whose command matches the regular expression"
            echo "  --rss           Use RSS instead of phys_footprint"
            echo "  -p, --precise   Deduplicate shared memory for multi-process groups via footprint"
            echo "  -e, --expert    Show compressor, reclaim, disk, misc, and fault detail"
            exit 0 ;;
        *) shift ;;
    esac
done

# Default -s 1 when -c is set without -s
if [ "$count" -gt 0 ] && [ "$seconds" -eq 0 ]; then
    seconds=1
fi

if [ -n "$filter" ]; then
    if ! awk -v re="$filter" 'BEGIN { if ("" ~ re) exit 0; exit 0 }' </dev/null >/dev/null 2>&1; then
        echo "Error: --filter requires a valid regular expression" >&2
        exit 1
    fi
fi

setup_colors

# ─── Main Loop ─────────────────────────────────────────────
iteration=0
while true; do
    if [ "$count" -gt 0 ] && [ "$iteration" -ge "$count" ]; then
        break
    fi

    collect_memory

    current_header=$header
    if [ "$iteration" -gt 0 ]; then
        current_header=0
    fi

    case "$format" in
        csv) print_csv "$current_header" ;;
        tsv) print_tsv "$current_header" ;;
        *)
            print_table
            if [ "$expert" -eq 1 ]; then
                print_expert
            fi
            print_top "$top_n" "$group" "$filter" "$use_rss" "$precise"
            ;;
    esac

    iteration=$((iteration +1))

    if [ "$seconds" -eq 0 ] || { [ "$count" -gt 0 ] && [ "$iteration" -ge "$count" ]; }; then
        break
    fi

    sleep "$seconds" || exit 130
done
