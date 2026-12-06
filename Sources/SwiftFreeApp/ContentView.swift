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
        }
        .background {
            VisualEffectView(material: .underWindowBackground)
                .ignoresSafeArea()
        }
        .background(WindowConfigurator())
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
                // ─── vm_stat Layer ────────────────────────────
                vmstatSection
                Divider()
                // ─── Compression ──────────────────────────────
                compressionSection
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

    // MARK: - vm_stat
    @ViewBuilder
    private var vmstatSection: some View {
        if let m = vm.info {
            VStack(alignment: .leading, spacing: 8) {
                Text(settings.text("vm_stat (Physical Layer)", zh: "vm_stat（物理层）")).font(.headline)
                Grid(alignment: .trailing, horizontalSpacing: 16, verticalSpacing: 4) {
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
                }
            }
        }
    }

    // MARK: - Compression
    @ViewBuilder
    private var compressionSection: some View {
        if let m = vm.info {
            VStack(alignment: .leading, spacing: 8) {
                Text(settings.text("Memory Compression", zh: "内存压缩")).font(.headline)
                Grid(alignment: .trailing, horizontalSpacing: 16, verticalSpacing: 4) {
                    GridRow {
                        Text("compressed").foregroundStyle(.secondary)
                        Text("original").foregroundStyle(.secondary)
                        Text("ratio").foregroundStyle(.secondary)
                        Text("saved").foregroundStyle(.secondary)
                    }
                    .font(.caption)
                    GridRow {
                        Text(h(m.compOccupiedKB))
                        Text(h(m.compStoredKB))
                        Text("\(m.compRatio)%")
                        Text(h(m.compSavedKB)).foregroundStyle(.green)
                    }
                    .font(.system(.body, design: .monospaced))
                }
            }
        }
    }

    // MARK: - vm_stat Page

    private var vmStatPage: some View {
        ScrollView {
            if let m = vm.info {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(settings.text("vm_stat (Physical Counters)", zh: "vm_stat（物理计数器）"))
                            .font(.headline)
                        Text(
                            "\(settings.text("Page size", zh: "页大小")) \(h(m.pageSize / 1024)) · "
                                + "\(m.totalPages.formatted()) \(settings.text("pages", zh: "页"))"
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }

                    Divider()

                    statGroup(title: settings.text("Pages", zh: "页"), rows: [
                        ("free", m.free),
                        ("active", m.active),
                        ("inactive", m.inactive),
                        ("speculative", m.speculative),
                        ("throttled", m.throttled),
                        ("wired down", m.wired),
                        ("purgeable", m.purgeable),
                        ("file-backed", m.fileBacked),
                        ("anonymous", m.anonymous),
                        ("stored in compressor", m.compressorStored),
                        ("occupied by compressor", m.compressorOccupied),
                    ])

                    Divider()

                    statGroup(title: settings.text("Events since boot", zh: "自启动以来的事件"), rows: [
                        ("translation faults", m.faults),
                        ("copy-on-write", m.copyOnWrite),
                        ("zero filled", m.zeroFilled),
                        ("reactivated", m.reactivations),
                        ("purged", m.purges),
                        ("compressions", m.compressions),
                        ("decompressions", m.decompressions),
                        ("pageins", m.pageIns),
                        ("pageouts", m.pageOuts),
                        ("swapins", m.swapIns),
                        ("swapouts", m.swapOuts),
                        ("object lookups", m.lookups),
                        ("object hits", m.hits),
                    ])
                }
                .padding()
            } else {
                ProgressView(settings.text("Collecting...", zh: "正在采集…"))
            }
        }
    }

    private func statGroup(title: String, rows: [(String, UInt64)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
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
                }
            }
        }
    }

    // MARK: - Helpers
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
                .fill(.ultraThinMaterial)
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
