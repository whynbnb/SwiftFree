#!/bin/sh
# free.sh — macOS memory usage display (Linux free-style)
# Standalone, no dependencies. Uses sysctl + vm_stat.
# Usage: ./free.sh [--csv|--tsv] [--no-header] [-s N] [-c N]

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
    else
        C_HDR="" C_HDR_OFF="" C_KEY="" C_RED="" C_RED_DIM=""
        C_BOLD_RED="" C_GREEN="" C_BOLD_GREEN="" C_DIM=""
        C_UNDERLINE="" C_UNDERLINE_OFF="" C_END=""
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

    # Logical categories
    HARDWARE_KB=0
    if [ "$USABLE_KB" -gt 0 ] && [ "$TOTAL_KB" -gt "$USABLE_KB" ]; then
        HARDWARE_KB=$((TOTAL_KB - USABLE_KB))
    fi
    KERNEL_KB=$WIRED_KB
    COMPRESSED_KB=$COMP_OCCUPIED_KB
    APP_KB=$((ANONYMOUS_KB - PURGEABLE_KB))
    CACHE_KB=$FILEBACKED_KB
    AVAILABLE_KB=$((FREE_KB + THROTTLED_KB))
    REUSABLE_KB=$((PURGEABLE_KB + CACHE_KB + AVAILABLE_KB))
    USED_KB=$((TOTAL_KB - REUSABLE_KB))

    # Compression
    COMP_SAVED_KB=$((COMP_STORED_KB - COMP_OCCUPIED_KB))
    if [ "$COMP_STORED_KB" -gt 0 ]; then
        COMP_RATIO=$((COMP_OCCUPIED_KB * 100 / COMP_STORED_KB))
    else
        COMP_RATIO=0
    fi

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

while [ $# -gt 0 ]; do
    case "$1" in
        --csv)format="csv";  shift ;;
        --tsv)       format="tsv";  shift ;;
        --no-header) header=0;shift ;;
        -s|--seconds) seconds="$2"; shift 2 ;;
        -c|--count)   count="$2";   shift 2 ;;
        -h|--help)
            echo "Usage: free.sh [--csv|--tsv] [--no-header] [-s N] [-c N]"
            echo "  --csvCSV output (flat, single line)"
            echo "  --tsv         TSV output (flat, single line)"
            echo "  --no-header   Suppress header in CSV/TSV"
            echo "  -s, --seconds N   Repeat every N seconds"
            echo "  -c, --count N     Repeat N times then exit"
            exit 0 ;;
        *) shift ;;
    esac
done

# Default -s 1 when -c is set without -s
if [ "$count" -gt 0 ] && [ "$seconds" -eq 0 ]; then
    seconds=1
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
        *)   print_table ;;
    esac

    iteration=$((iteration +1))

    if [ "$seconds" -eq 0 ] || { [ "$count" -gt 0 ] && [ "$iteration" -ge "$count" ]; }; then
        break
    fi

    sleep "$seconds" || exit 130
done
