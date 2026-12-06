import SwiftUI
import SwiftFreeCore

/// Sidebar sections of the main window.
///
/// New monitors can be added as additional cases; the split view and the
/// sidebar list pick them up automatically.
enum AppSection: String, CaseIterable, Identifiable {
    case overview
    case vmStat

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "Overview"
        case .vmStat: return "vm_stat"
        }
    }

    var systemImage: String {
        switch self {
        case .overview: return "gauge"
        case .vmStat: return "memorychip"
        }
    }
}

struct ContentView: View {
    @ObservedObject var vm: MemoryViewModel
    @ObservedObject var settings: AppSettings
    @State private var selection: AppSection? = .overview

    var body: some View {
        NavigationSplitView {
            List(AppSection.allCases, selection: $selection) { section in
                Label(sectionTitle(section), systemImage: section.systemImage)
                    .tag(section)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 160, ideal: 180, max: 240)
        } detail: {
            detailView
                .background(Color(nsColor: .controlBackgroundColor))
        }
        .frame(minWidth: 720, minHeight: 520)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    ForEach([1.0, 2.0, 5.0, 10.0], id: \.self) { value in
                        Button {
                            vm.updateInterval(value)
                        } label: {
                            if vm.interval == value {
                                Label(settings.intervalTitle(value), systemImage: "checkmark")
                            } else {
                                Text(settings.intervalTitle(value))
                            }
                        }
                    }
                } label: {
                    Label(settings.intervalTitle(vm.interval, short: true), systemImage: "timer")
                        .labelStyle(.titleAndIcon)
                }
                .help(settings.text("Refresh interval", zh: "刷新间隔"))
            }

            ToolbarItem(placement: .primaryAction) {
                Button {
                    vm.toggleLock()
                } label: {
                    Label(
                        vm.isLocked
                            ? settings.text("Unlock", zh: "解锁")
                            : settings.text("Lock", zh: "锁定"),
                        systemImage: vm.isLocked ? "lock.fill" : "lock.open"
                    )
                }
                .help(
                    vm.isLocked
                        ? settings.text("Resume automatic refresh", zh: "恢复自动刷新")
                        : settings.text("Pause automatic refresh", zh: "暂停自动刷新")
                )
            }

            ToolbarItem(placement: .primaryAction) {
                Button {
                    vm.refresh()
                } label: {
                    Label(settings.text("Refresh Now", zh: "立即刷新"), systemImage: "arrow.clockwise")
                }
                .help(settings.text("Refresh now", zh: "立即刷新"))
            }
        }
    }

    @ViewBuilder
    private var detailView: some View {
        switch selection ?? .overview {
        case .overview:
            dashboard
        case .vmStat:
            vmStatPage
        }
    }

    // MARK: - Dashboard

    private var dashboard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // ─── Overview ──────────────────────────────────
                overviewSection
                Divider()
                // ─── Detail Layer ─────────────────────────────
                detailSection
                Divider()
                // ─── vm_stat + Compression ────────────────────
                vmstatAndCompressionSection
            }
            .padding()
        }
    }

    // MARK: - Overview
    @ViewBuilder
    private var overviewSection: some View {
        if let m = vm.info {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text(settings.text("Memory Overview", zh: "内存概览")).font(.headline)
                    Spacer()
                    if vm.isLocked {
                        Label(settings.text("Locked", zh: "已锁定"), systemImage: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                HStack(spacing: 20) {
                    memCard(settings.text("Total", zh: "总量"), m.totalKB, color: .primary)
                    memCard(settings.text("Used", zh: "已用"), m.usedKB, color: usageColor(m.usedPercent))
                    memCard(settings.text("Reusable", zh: "可回收"), m.reusableKB, color: .green)
                }

                // Usage bar
                GeometryReader { geo in
                    let pct = min(m.usedPercent / 100.0, 1.0)
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.primary.opacity(0.1))
                        RoundedRectangle(cornerRadius: 4)
                            .fill(usageColor(m.usedPercent))
                            .frame(width: geo.size.width * pct)
                    }
                }
                .frame(height: 8)

                // Swap
                HStack(spacing: 20) {
                    memCard(settings.text("Swap Total", zh: "Swap 总量"), m.swapTotalKB, color: .primary)
                    memCard(
                        settings.text("Swap Used", zh: "Swap 已用"),
                        m.swapUsedKB,
                        color: m.swapUsedPercent > 50 ? .red : .secondary
                    )
                    memCard(settings.text("Swap Free", zh: "Swap 可用"), m.swapFreeKB, color: .green)
                }
            }
        } else {
            ProgressView(settings.text("Collecting...", zh: "正在采集…"))
        }
    }

    // MARK: - Detail
    @ViewBuilder
    private var detailSection: some View {
        if let m = vm.info {
            VStack(alignment: .leading, spacing: 8) {
                Text(settings.text("Detail (Logic Layer)", zh: "详情（逻辑层）")).font(.headline)
                Grid(alignment: .trailing, horizontalSpacing: 16, verticalSpacing: 4) {
                    GridRow {
                        Text("hardware").fontWeight(.medium).foregroundStyle(.secondary)
                        Text("wired").fontWeight(.medium).foregroundStyle(.secondary)
                        Text("compressed").fontWeight(.medium).foregroundStyle(.secondary)
                        Text("app").fontWeight(.medium).foregroundStyle(.secondary)
                        Text("purgeable").fontWeight(.medium).foregroundStyle(.secondary)
                        Text("cache").fontWeight(.medium).foregroundStyle(.secondary)
                        Text("available").fontWeight(.medium).foregroundStyle(.secondary)
                    }
                    .font(.caption)
                    GridRow {
                        Text(h(m.hardwareKB)).foregroundStyle(.red.opacity(0.6))
                        Text(h(m.kernelKB)).foregroundStyle(.red)
                        Text(h(m.compressedKB)).foregroundStyle(.red)
                        Text(h(m.appKB)).foregroundStyle(.red)
                        Text(h(m.purgeableKB)).foregroundStyle(.green)
                        Text(h(m.cacheKB)).foregroundStyle(.green)
                        Text(h(m.availableKB)).foregroundStyle(.green)
                    }
                    .font(.system(.body, design: .monospaced))
                }
            }
        }
    }

    // MARK: - vm_stat & Compression
    @ViewBuilder
    private var vmstatAndCompressionSection: some View {
        if let m = vm.info {
            Grid(alignment: .trailing, horizontalSpacing: 16, verticalSpacing: 4) {
                GridRow {
                    HStack(alignment: .firstTextBaseline) {
                        Text(settings.text("vm_stat Summary", zh: "vm_stat 摘要")).font(.headline)
                        Spacer()
                        Button {
                            selection = .vmStat
                        } label: {
                            Text(settings.text("View all", zh: "查看全部"))
                                .font(.caption)
                        }
                        .buttonStyle(.link)
                        .help(settings.text("Open the full vm_stat page", zh: "打开完整的 vm_stat 页面"))
                    }
                    .gridCellColumns(8)
                }

                GridRow {
                    Text("hardware").foregroundStyle(.secondary)
                    Text("wired").foregroundStyle(.secondary)
                    Text("compressed").foregroundStyle(.secondary)
                    Text("active").foregroundStyle(.secondary)
                    Text("inactive").foregroundStyle(.secondary)
                    Text("spec").foregroundStyle(.secondary)
                    Text("free").foregroundStyle(.secondary)
                    Text("throt").foregroundStyle(.secondary)
                }
                .font(.caption)

                GridRow {
                    Text(h(m.hardwareKB)).foregroundStyle(.secondary)
                    Text(h(m.wiredKB)).foregroundStyle(.secondary)
                    Text(h(m.compOccupiedKB)).foregroundStyle(.secondary)
                    Text(h(m.activeKB)).foregroundStyle(.secondary)
                    Text(h(m.inactiveKB)).foregroundStyle(.secondary)
                    Text(h(m.speculativeKB)).foregroundStyle(.secondary)
                    Text(h(m.freeKB)).foregroundStyle(.green)
                    Text(h(m.throttledKB)).foregroundStyle(.green)
                }
                .font(.system(.body, design: .monospaced))

                // The compression metrics share columns 3–6 with the vm_stat
                // summary above so the two tables line up vertically.
                GridRow {
                    Text(settings.text("Memory Compression", zh: "内存压缩"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .gridCellColumns(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("compressed").foregroundStyle(.secondary)
                    Text("original").foregroundStyle(.secondary)
                    Text("ratio").foregroundStyle(.secondary)
                    Text("saved").foregroundStyle(.secondary)
                    Color.clear.gridCellColumns(2)
                }
                .font(.caption)

                GridRow {
                    Color.clear.gridCellColumns(2)
                    Text(h(m.compOccupiedKB)).foregroundStyle(.secondary)
                    Text(h(m.compStoredKB)).foregroundStyle(.secondary)
                    Text("\(m.compRatio)%").foregroundStyle(.secondary)
                    Text(h(m.compSavedKB)).foregroundStyle(.green)
                    Color.clear.gridCellColumns(2)
                }
                .font(.system(.body, design: .monospaced))
            }
        }
    }

    // MARK: - vm_stat Page

    private var vmStatPage: some View {
        ScrollView {
            if let m = vm.info {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(settings.text("vm_stat (Physical Counters)", zh: "vm_stat（物理计数器）"))
                                .font(.headline)
                            Spacer()
                            if vm.isLocked {
                                Label(settings.text("Locked", zh: "已锁定"), systemImage: "lock.fill")
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                            }
                        }
                        Text(
                            "\(settings.text("Page size", zh: "页大小")) \(h(m.pageSize / 1024)) · "
                                + "\(m.totalPages.formatted()) \(settings.text("pages", zh: "页")) · "
                                + "\(h(m.totalKB))"
                                + updatedSuffix
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }

                    Divider()

                    pageTable(m)

                    Divider()

                    countTable(
                        title: settings.text("Events since boot", zh: "自启动以来的事件"),
                        rows: [
                            (
                                "translation faults", m.faults,
                                settings.text("Address translation faults since boot.", zh: "自启动以来的地址转换错误次数。")
                            ),
                            (
                                "copy-on-write", m.copyOnWrite,
                                settings.text("Copy-on-write faults since boot.", zh: "自启动以来的写时复制次数。")
                            ),
                            (
                                "zero filled", m.zeroFilled,
                                settings.text("Pages zero-filled on demand since boot.", zh: "自启动以来按需清零的页数。")
                            ),
                            (
                                "reactivated", m.reactivations,
                                settings.text("Inactive pages reactivated since boot.", zh: "自启动以来重新激活的非活跃页数。")
                            ),
                            (
                                "purged", m.purges,
                                settings.text("Pages purged since boot.", zh: "自启动以来被清除的页数。")
                            ),
                            (
                                "compressions", m.compressions,
                                settings.text("Compression operations since boot.", zh: "自启动以来的压缩次数。")
                            ),
                            (
                                "decompressions", m.decompressions,
                                settings.text("Decompression operations since boot.", zh: "自启动以来的解压次数。")
                            ),
                            (
                                "pageins", m.pageIns,
                                settings.text("Pages read from disk since boot.", zh: "自启动以来从磁盘读入的页数。")
                            ),
                            (
                                "pageouts", m.pageOuts,
                                settings.text("Pages written to disk since boot.", zh: "自启动以来写入磁盘的页数。")
                            ),
                            (
                                "swapins", m.swapIns,
                                settings.text("Pages swapped in since boot.", zh: "自启动以来换入的页数。")
                            ),
                            (
                                "swapouts", m.swapOuts,
                                settings.text("Pages swapped out since boot.", zh: "自启动以来换出的页数。")
                            ),
                        ]
                    )

                    Divider()

                    countTable(
                        title: settings.text("Object cache", zh: "对象缓存"),
                        caption: settings.text(
                            "Provided by vm_statistics64 but not printed by vm_stat.",
                            zh: "由 vm_statistics64 提供，vm_stat 命令不显示。"
                        ),
                        rows: [
                            (
                                "object lookups", m.lookups,
                                settings.text("Object cache lookups since boot.", zh: "自启动以来的对象缓存查找次数。")
                            ),
                            (
                                "object hits", m.hits,
                                settings.text("Object cache hits since boot.", zh: "自启动以来的对象缓存命中次数。")
                            ),
                        ]
                    )
                }
                .padding()
            } else {
                ProgressView(settings.text("Collecting...", zh: "正在采集…"))
            }
        }
    }

    private func pageTable(_ m: MemoryInfo) -> some View {
        let rows: [(String, UInt64, Bool, String)] = [
            ("free", m.free, true, settings.text("Pages not in use.", zh: "完全空闲的页。")),
            ("active", m.active, true, settings.text("Pages recently used.", zh: "最近被访问的活跃页。")),
            (
                "inactive", m.inactive, true,
                settings.text("Pages not recently used but still in memory.", zh: "近期未访问但仍在内存中的页。")
            ),
            (
                "speculative", m.speculative, true,
                settings.text("Pages read ahead from disk but not yet used.", zh: "从磁盘预读、尚未真正使用的页。")
            ),
            ("throttled", m.throttled, true, settings.text("Pages whose I/O is throttled.", zh: "I/O 被节流的页。")),
            (
                "wired down", m.wired, true,
                settings.text("Pages locked by the kernel and cannot be paged out.", zh: "内核锁定、不可换出的页。")
            ),
            (
                "purgeable", m.purgeable, true,
                settings.text("Pages the system can purge under memory pressure.", zh: "内存压力下系统可清除的页。")
            ),
            (
                "file-backed", m.fileBacked, true,
                settings.text("Pages backed by files, including caches.", zh: "由文件支持的页，包括文件缓存。")
            ),
            (
                "anonymous", m.anonymous, true,
                settings.text("Anonymous memory used by apps and processes.", zh: "应用与进程使用的匿名内存。")
            ),
            (
                "stored in compressor", m.compressorStored, false,
                settings.text(
                    "Original uncompressed size of data in the compressor.",
                    zh: "压缩器中数据的原始未压缩大小。"
                )
            ),
            (
                "occupied by compressor", m.compressorOccupied, true,
                settings.text(
                    "Physical pages currently held by the compressor.",
                    zh: "压缩器当前占用的物理页。"
                )
            ),
        ]
        let pageKB = m.pageSize / 1024

        return VStack(alignment: .leading, spacing: 8) {
            Text(settings.text("Pages", zh: "页"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(
                settings.text(
                    "Shares are relative to total physical pages; counters overlap and do not sum to 100%.",
                    zh: "占比相对于物理页总数；各计数器存在重叠，总和不一定为 100%。"
                )
            )
            .font(.caption2)
            .foregroundStyle(.tertiary)
            Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 4) {
                GridRow {
                    Text(settings.text("Counter", zh: "计数器"))
                    Text(settings.text("Pages", zh: "页数"))
                        .frame(minWidth: 80, alignment: .trailing)
                    Text(settings.text("Size", zh: "大小"))
                        .frame(minWidth: 64, alignment: .trailing)
                    Text(settings.text("Share", zh: "占比"))
                        .frame(minWidth: 52, alignment: .trailing)
                }
                .font(.caption2)
                .foregroundStyle(.secondary)

                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    let share = m.totalPages > 0
                        ? Double(row.1) / Double(m.totalPages) * 100
                        : 0
                    GridRow {
                        Text(row.0)
                            .foregroundStyle(.secondary)
                        Text(row.1.formatted())
                            .monospacedDigit()
                            .frame(minWidth: 80, alignment: .trailing)
                        Text(h(row.1 * pageKB))
                            .monospacedDigit()
                            .frame(minWidth: 64, alignment: .trailing)
                            .foregroundStyle(.secondary)
                        Text(row.2 ? String(format: "%.1f%%", share) : "—")
                            .monospacedDigit()
                            .frame(minWidth: 52, alignment: .trailing)
                            .foregroundStyle(.secondary)
                    }
                    .font(.system(.body, design: .monospaced))
                    .help(row.3)
                }
            }
        }
    }

    private func countTable(
        title: String,
        caption: String? = nil,
        rows: [(String, UInt64, String)]
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let caption {
                Text(caption)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 4) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    GridRow {
                        Text(row.0)
                            .foregroundStyle(.secondary)
                        Text(row.1.formatted())
                            .monospacedDigit()
                            .frame(minWidth: 120, alignment: .trailing)
                    }
                    .font(.system(.body, design: .monospaced))
                    .help(row.2)
                }
            }
        }
    }

    // MARK: - Helpers
    private var updatedSuffix: String {
        guard let updated = vm.lastUpdated else { return "" }
        let time = updated.formatted(date: .omitted, time: .standard)
        return " · \(settings.text("Updated", zh: "更新于")) \(time)"
    }

    private func sectionTitle(_ section: AppSection) -> String {
        switch section {
        case .overview:
            return settings.text("Overview", zh: "概览")
        case .vmStat:
            return "vm_stat"
        }
    }

    private func h(_ kb: UInt64) -> String {
        MemoryInfo.humanReadable(kb)
    }

    private func memCard(_ label: String, _ kb: UInt64, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(h(kb))
                .font(.system(.title2, design: .monospaced, weight: .semibold))
                .foregroundStyle(color)
        }
        .frame(minWidth: 100)
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(.regularMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private func usageColor(_ pct: Double) -> Color {
        if pct > 80 { return .red }
        if pct > 50 { return .yellow }
        return .green
    }
}
