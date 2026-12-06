import AppKit
import SwiftUI
import UniformTypeIdentifiers
import SwiftFreeCore

/// Sidebar sections of the main window.
///
/// New monitors can be added as additional cases; the split view and the
/// sidebar list pick them up automatically.
enum AppSection: String, CaseIterable, Identifiable {
    case overview
    case processes
    case expert
    case vmStat

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "Overview"
        case .processes: return "Processes"
        case .vmStat: return "vm_stat"
        case .expert: return "Details"
        }
    }

    var systemImage: String {
        switch self {
        case .overview: return "gauge"
        case .processes: return "list.number"
        case .vmStat: return "memorychip"
        case .expert: return "list.bullet.rectangle"
        }
    }
}

struct ContentView: View {
    @ObservedObject var vm: MemoryViewModel
    @ObservedObject var settings: AppSettings
    @Environment(\.openWindow) private var openWindow
    @State private var selection: AppSection? = .overview
    @State private var identityFocus: MemoryIdentity = .total

    var body: some View {
        NavigationSplitView {
            List(sidebarSections, selection: $selection) { section in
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
        .onChange(of: settings.showVMStat) { _, visible in
            if !visible, selection == .vmStat {
                selection = .overview
            }
        }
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

            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button {
                        exportState()
                    } label: {
                        Label(
                            settings.text("Export Current State…", zh: "导出当前状态…"),
                            systemImage: "square.and.arrow.up"
                        )
                    }
                    .disabled(vm.info == nil)

                    Button {
                        saveScreenshot()
                    } label: {
                        Label(
                            settings.text("Save Screenshot…", zh: "保存截图…"),
                            systemImage: "camera"
                        )
                    }

                    Divider()

                    Button {
                        copySummary()
                    } label: {
                        Label(
                            settings.text("Copy Summary", zh: "复制摘要"),
                            systemImage: "doc.on.doc"
                        )
                    }
                    .disabled(vm.info == nil)

                    Divider()

                    Button {
                        openWindow(id: "help")
                    } label: {
                        Label(
                            settings.text("Help", zh: "帮助"),
                            systemImage: "questionmark.circle"
                        )
                    }
                } label: {
                    Label(settings.text("More", zh: "更多"), systemImage: "ellipsis.circle")
                        .labelStyle(.iconOnly)
                }
                .help(settings.text("More actions", zh: "更多操作"))
            }
        }
    }

    @ViewBuilder
    private var detailView: some View {
        switch selection ?? .overview {
        case .overview:
            dashboard
        case .processes:
            processesPage
        case .vmStat:
            vmStatPage
        case .expert:
            expertPage
        }
    }

    private var sidebarSections: [AppSection] {
        AppSection.allCases.filter { $0 != .vmStat || settings.showVMStat }
    }

    // MARK: - Snapshot actions

    private func exportState() {
        guard let info = vm.info else { return }

        let processes = vm.processes.map { process in
            StateExport.ProcessRow(
                name: process.name,
                command: process.command,
                pids: process.pids,
                memoryKB: process.memoryKB,
                elapsed: process.elapsed,
                processCount: process.processCount
            )
        }
        let payload = StateExport(
            exportedAt: Date(),
            appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
            summary: StateExport.Summary(
                totalKB: info.totalKB,
                usedKB: info.usedKB,
                usedPercent: info.usedPercent,
                reusableKB: info.reusableKB,
                swapTotalKB: info.swapTotalKB,
                swapUsedKB: info.swapUsedKB,
                swapFreeKB: info.swapFreeKB,
                swapUsedPercent: info.swapUsedPercent,
                pressureLevel: info.pressureLevel.rawValue,
                pressurePercent: info.pressurePercent
            ),
            memory: info,
            processGrouping: vm.processGroup.rawValue,
            usesPhysicalFootprint: !vm.processUseRSS,
            precise: vm.processPrecise,
            processesUpdated: vm.processesUpdated,
            processes: processes
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        do {
            let data = try encoder.encode(payload)
            save(data: data, suggestedName: "SwiftFree-\(timestamp()).json", contentType: .json)
        } catch {
            presentError(error)
        }
    }

    private func saveScreenshot() {
        guard let window = snapshotWindow(), let content = window.contentView else { return }
        let view = content.superview ?? content
        let bounds = view.bounds
        guard let representation = view.bitmapImageRepForCachingDisplay(in: bounds) else { return }
        view.cacheDisplay(in: bounds, to: representation)
        guard let data = representation.representation(using: .png, properties: [:]) else { return }
        save(data: data, suggestedName: "SwiftFree-\(timestamp()).png", contentType: .png)
    }

    private func copySummary() {
        guard let info = vm.info else { return }

        let pressurePercent = info.pressurePercent.map { "\(Int($0.rounded()))%" } ?? "—"
        var lines = [
            "\(settings.text("SwiftFree memory snapshot", zh: "SwiftFree 内存快照")) · \(Date().formatted(date: .abbreviated, time: .standard))",
            "Total: \(MemoryInfo.humanReadable(info.totalKB)) · Used: \(MemoryInfo.humanReadable(info.usedKB)) (\(Int(info.usedPercent.rounded()))%) · Reusable: \(MemoryInfo.humanReadable(info.reusableKB))",
            "Swap: \(MemoryInfo.humanReadable(info.swapUsedKB)) / \(MemoryInfo.humanReadable(info.swapTotalKB)) (\(Int(info.swapUsedPercent.rounded()))%)",
            "Pressure: \(info.pressureLevel.title(settings)) \(pressurePercent) (level \(info.pressureLevel.rawValue))",
        ]

        if !vm.processes.isEmpty {
            let metric = vm.processUseRSS ? "RSS" : "phys_footprint"
            lines.append("")
            lines.append("\(settings.text("Top processes", zh: "内存占用前几")) (\(vm.processGroup.rawValue), \(metric)):")
            for (index, process) in vm.processes.prefix(5).enumerated() {
                lines.append("\(index + 1). \(process.name) — \(MemoryInfo.humanReadable(process.memoryKB))")
            }
        }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(lines.joined(separator: "\n"), forType: .string)
    }

    private func save(data: Data, suggestedName: String, contentType: UTType) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [contentType]
        panel.nameFieldStringValue = suggestedName
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false

        let completion: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .OK, let url = panel.url else { return }
            do {
                try data.write(to: url, options: .atomic)
            } catch {
                presentError(error)
            }
        }

        if let window = snapshotWindow() {
            panel.beginSheetModal(for: window, completionHandler: completion)
        } else {
            panel.begin(completionHandler: completion)
        }
    }

    private func snapshotWindow() -> NSWindow? {
        NSApp.windows.first { $0.canBecomeMain && !($0 is NSPanel) && $0.title == "SwiftFree" }
            ?? NSApp.mainWindow
            ?? NSApp.keyWindow
    }

    private func timestamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HHmmss"
        return formatter.string(from: Date())
    }

    private func presentError(_ error: Error) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = settings.text("Could not save the file", zh: "无法保存文件")
        alert.informativeText = error.localizedDescription
        alert.runModal()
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
                if settings.showVMStat {
                    Divider()
                    // ─── vm_stat + Compression ────────────────
                    vmstatAndCompressionSection
                }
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
                    Image(systemName: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .help(activityMonitorSummary)
                    Spacer()
                    if vm.isLocked {
                        Label(settings.text("Locked", zh: "已锁定"), systemImage: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                HStack(spacing: 20) {
                    Button {
                        setIdentity(.total)
                    } label: {
                        memCard(
                            settings.text("Total", zh: "总量"),
                            m.totalKB,
                            color: .primary,
                            selected: identityFocus == .total
                        )
                    }
                    .buttonStyle(.plain)
                    .help(
                        settings.text(
                            "Activity Monitor · Physical Memory\nClick to highlight the total identity.",
                            zh: "活动监视器 · 物理内存\n点击高亮总量恒等关系。"
                        )
                    )

                    Button {
                        setIdentity(.used)
                    } label: {
                        memCard(
                            settings.text("Used", zh: "已用"),
                            m.usedKB,
                            color: usageColor(m.usedPercent),
                            selected: identityFocus == .used
                        )
                    }
                    .buttonStyle(.plain)
                    .help(
                        settings.text(
                            "Activity Monitor · Memory Used\n≈ Used (hardware + wired + compressed + app)\nClick to highlight the used identity.",
                            zh: "活动监视器 · 已使用内存\n≈ 已用（hardware + wired + compressed + app）\n点击高亮已用恒等关系。"
                        )
                    )

                    Button {
                        setIdentity(.reusable)
                    } label: {
                        memCard(
                            settings.text("Reusable", zh: "可回收"),
                            m.reusableKB,
                            color: .green,
                            selected: identityFocus == .reusable
                        )
                    }
                    .buttonStyle(.plain)
                    .help(
                        settings.text(
                            "Activity Monitor has no direct equivalent\nIt combines reclaimable memory\nClick to highlight the reusable identity.",
                            zh: "活动监视器没有直接对应项\n它汇总了可回收内存\n点击高亮可回收恒等关系。"
                        )
                    )
                }

                // Usage bar
                if settings.showUsageBars {
                    usageBar(
                        fraction: m.usedPercent / 100,
                        color: usageColor(m.usedPercent),
                        total: MemoryInfo.humanReadable(m.totalKB)
                    )
                }

                // Swap
                HStack(spacing: 20) {
                    memCard(settings.text("Swap Total", zh: "Swap 总量"), m.swapTotalKB, color: .primary)
                        .help(settings.text("Activity Monitor shows only used swap.", zh: "活动监视器只显示已使用的交换。"))
                    memCard(
                        settings.text("Swap Used", zh: "Swap 已用"),
                        m.swapUsedKB,
                        color: usageColor(m.swapUsedPercent)
                    )
                    .help(settings.text("Activity Monitor · Swap Used.", zh: "活动监视器 · 已使用的交换。"))
                    memCard(settings.text("Swap Free", zh: "Swap 可用"), m.swapFreeKB, color: .green)
                        .help(settings.text("Activity Monitor shows only used swap.", zh: "活动监视器只显示已使用的交换。"))
                }

                if settings.showUsageBars {
                    usageBar(
                        fraction: m.swapUsedPercent / 100,
                        color: usageColor(m.swapUsedPercent),
                        total: MemoryInfo.humanReadable(m.swapTotalKB)
                    )
                }

                if settings.showMemoryPressure {
                    memoryPressureView(m)
                }
            }
        } else {
            ProgressView(settings.text("Collecting...", zh: "正在采集…"))
        }
    }

    // MARK: - Usage bars

    /// A horizontal usage bar with ticks at the 50% and 80% colour thresholds.
    /// The axis labels show the threshold percentages and the total at the end.
    private func usageBar(fraction: Double, color: Color, total: String) -> some View {
        let clamped = min(max(fraction, 0), 1)
        return VStack(spacing: 2) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.primary.opacity(0.1))
                    RoundedRectangle(cornerRadius: 4)
                        .fill(color)
                        .frame(width: geo.size.width * clamped)
                    ForEach([0.5, 0.8], id: \.self) { tick in
                        Rectangle()
                            .fill(Color.primary.opacity(0.35))
                            .frame(width: 1)
                            .offset(x: geo.size.width * tick)
                    }
                }
            }
            .frame(height: 8)

            GeometryReader { geo in
                ZStack {
                    ForEach([0.5, 0.8], id: \.self) { tick in
                        Text("\(Int((tick * 100).rounded()))%")
                            .position(x: geo.size.width * tick, y: 6)
                    }
                }
                .overlay(alignment: .leading) {
                    Text("0")
                }
                .overlay(alignment: .trailing) {
                    Text(total)
                }
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.tertiary)
            .frame(height: 12)
        }
    }

    // MARK: - Memory pressure

    @ViewBuilder
    private func memoryPressureView(_ m: MemoryInfo) -> some View {
        let color = m.pressureLevel.color
        let percent = m.pressurePercent.map { min(max($0, 0), 100) }

        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(settings.text("Memory Pressure", zh: "内存压力"))
                    .font(.headline)
                Image(systemName: "info.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .help(
                        settings.text(
                            "Memory pressure reflects whether macOS can satisfy new memory requests, not how much RAM is in use. Green (normal) means healthy; orange (warning) means macOS is compressing and reclaiming; red (critical) means it is swapping heavily. The level comes from `kern.memorystatus_vm_pressure_level` (1/2/4); the percentage is 100 − `kern.memorystatus_level`, the value Activity Monitor plots.",
                            zh: "内存压力反映 macOS 能否及时满足新的内存请求，而不是已用内存的比例。绿色（正常）表示健康；橙色（警告）表示系统正在压缩和回收内存；红色（严重）表示已在大幅使用 Swap。等级来自 `kern.memorystatus_vm_pressure_level`（1/2/4）；百分比为 100 − `kern.memorystatus_level`，与活动监视器绘制的数值一致。"
                        )
                    )
                Spacer()
                HStack(spacing: 6) {
                    Circle()
                        .fill(color)
                        .frame(width: 8, height: 8)
                    Text(m.pressureLevel.title(settings))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(color)
                    if let percent {
                        Text("\(Int(percent.rounded()))%")
                            .font(.system(.subheadline, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Color.primary.opacity(0.1))
                    if let percent {
                        RoundedRectangle(cornerRadius: 5)
                            .fill(color)
                            .frame(width: geo.size.width * percent / 100)
                    }
                    ForEach([0.5, 0.66], id: \.self) { fraction in
                        Rectangle()
                            .fill(Color.primary.opacity(0.35))
                            .frame(width: 1)
                            .offset(x: geo.size.width * fraction)
                    }
                }
            }
            .frame(height: 10)

            HStack(spacing: 16) {
                pressureLegend(.normal, range: "0–50%")
                pressureLegend(.warning, range: "50–66%")
                pressureLegend(.critical, range: "66–100%")
            }
        }
        .padding(12)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
    }

    private func pressureLegend(_ level: MemoryPressureLevel, range: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(level.color)
                .frame(width: 6, height: 6)
            Text(level.title(settings))
                .foregroundStyle(.secondary)
            Text(range)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.tertiary)
        }
        .font(.caption)
    }

    // MARK: - Detail
    @ViewBuilder
    private var detailSection: some View {
        if let m = vm.info {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 10) {
                    Text(settings.text("Detail (Logic Layer)", zh: "详情（逻辑层）"))
                        .font(.headline)

                    Spacer(minLength: 12)

                    Picker(
                        settings.text("Identity", zh: "恒等关系"),
                        selection: $identityFocus
                    ) {
                        ForEach(MemoryIdentity.allCases) { identity in
                            Text(identity.title(chinese: settings.isChinese))
                                .tag(identity)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: settings.isChinese ? 260 : 300)
                    .help(
                        settings.text(
                            "Highlight an identity relationship",
                            zh: "高亮一组恒等关系"
                        )
                    )

                    Image(systemName: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .help(
                            settings.text(
                                "Switch the picker, click a card, or click a value to highlight an identity.\n≈ means the counters are sampled at slightly different moments.",
                                zh: "切换分段控件、点击卡片或数值可高亮一组恒等关系。\n≈ 表示各计数器采集时间略有先后。"
                            )
                        )
                }

                identityEquation(m)

                Grid(alignment: .trailing, horizontalSpacing: 16, verticalSpacing: 4) {
                    GridRow {
                        detailGridCell("hardware", value: "hardware", color: .secondary, isHeader: true)
                        detailGridCell("wired", value: "wired", color: .secondary, isHeader: true)
                        detailGridCell("compressed", value: "compressed", color: .secondary, isHeader: true)
                        detailGridCell("app", value: "app", color: .secondary, isHeader: true)
                        detailGridCell("purgeable", value: "purgeable", color: .secondary, isHeader: true)
                        detailGridCell("cache", value: "cache", color: .secondary, isHeader: true)
                        detailGridCell("available", value: "available", color: .secondary, isHeader: true)
                    }
                    GridRow {
                        detailGridCell("hardware", value: h(m.hardwareKB), color: .red.opacity(0.6), isHeader: false)
                        detailGridCell("wired", value: h(m.kernelKB), color: .red, isHeader: false)
                        detailGridCell("compressed", value: h(m.compressedKB), color: .red, isHeader: false)
                        detailGridCell("app", value: h(m.appKB), color: .red, isHeader: false)
                        detailGridCell("purgeable", value: h(m.purgeableKB), color: .green, isHeader: false)
                        detailGridCell("cache", value: h(m.cacheKB), color: .green, isHeader: false)
                        detailGridCell("available", value: h(m.availableKB), color: .green, isHeader: false)
                    }
                }
                .animation(.easeInOut(duration: 0.18), value: identityFocus)
            }
        }
    }

    private func identityValue(_ identity: MemoryIdentity, _ m: MemoryInfo) -> UInt64 {
        switch identity {
        case .total: return m.totalKB
        case .used: return m.usedKB
        case .reusable: return m.reusableKB
        case .available: return m.availableKB
        }
    }

    /// A one-line equation for the selected identity, with the current value
    /// and the same colours used by the Detail grid.
    private func identityEquation(_ m: MemoryInfo) -> some View {
        let identity = identityFocus
        let terms = identity.terms(chinese: settings.isChinese)

        return HStack(spacing: 4) {
            Text(identity.title(chinese: settings.isChinese))
                .fontWeight(.semibold)
                .foregroundStyle(identity.color)

            Text(h(identityValue(identity, m)))
                .foregroundStyle(.primary)

            Text(identity.relation)
                .foregroundStyle(.secondary)

            ForEach(Array(terms.enumerated()), id: \.offset) { index, term in
                if index > 0 {
                    Text("+").foregroundStyle(.tertiary)
                }
                Text(term.text).foregroundStyle(term.color)
            }

            Spacer(minLength: 0)
        }
        .font(.system(.caption, design: .monospaced))
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            Color.primary.opacity(0.04),
            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
        )
        .help(
            settings.text(
                "The equation updates with the selected identity.\nClick a value in the grid to jump to its group.",
                zh: "方程式随所选恒等关系更新。\n点击网格中的数值可跳到对应分组。"
            )
        )
    }

    private func detailGridCell(
        _ term: String,
        value: String,
        color: Color,
        isHeader: Bool
    ) -> some View {
        let focused = identityFocus.detailTerms.contains(term)
        let dimmed = identityFocus.dimsDetail && !focused
        let foreground: Color = isHeader
            ? (focused ? identityFocus.color : .secondary)
            : color

        return Text(value)
            .font(isHeader ? .caption : .system(.body, design: .monospaced))
            .fontWeight(isHeader ? (focused ? .semibold : .medium) : .regular)
            .foregroundStyle(foreground)
            .opacity(dimmed ? 0.3 : 1)
            .padding(.horizontal, 3)
            .padding(.vertical, 1)
            .background {
                if focused {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(identityFocus.color.opacity(0.14))
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { selectIdentity(for: term) }
            .help(detailActivityHint(for: term))
    }

    /// Activity Monitor equivalents for the Detail grid. Terms that Activity
    /// Monitor does not expose separately explain that explicitly.
    private func detailActivityHint(for term: String) -> String {
        let mapping: String
        switch term {
        case "hardware":
            mapping = settings.text(
                "Activity Monitor does not show hardware-reserved memory separately.",
                zh: "活动监视器不单独显示硬件保留内存。"
            )
        case "wired":
            mapping = settings.text("Activity Monitor · Wired Memory.", zh: "活动监视器 · 联动内存。")
        case "compressed":
            mapping = settings.text("Activity Monitor · Compressed.", zh: "活动监视器 · 被压缩。")
        case "app":
            mapping = settings.text("Activity Monitor · App Memory.", zh: "活动监视器 · App 内存。")
        case "purgeable":
            mapping = settings.text(
                "Activity Monitor does not show purgeable memory separately.",
                zh: "活动监视器不单独显示可清除内存。"
            )
        case "cache":
            mapping = settings.text(
                "Activity Monitor · Cached Files (approximate).",
                zh: "活动监视器 · 已缓存文件（近似）。"
            )
        case "available":
            mapping = settings.text(
                "Activity Monitor does not show available memory separately.",
                zh: "活动监视器不单独显示可用内存。"
            )
        default:
            mapping = ""
        }

        return mapping + "\n" + settings.text(
            "Click to highlight this identity.",
            zh: "点击高亮这组恒等关系。"
        )
    }

    private func setIdentity(_ identity: MemoryIdentity) {
        withAnimation(.easeInOut(duration: 0.18)) {
            identityFocus = identity
        }
    }

    private func selectIdentity(for term: String) {
        let target: MemoryIdentity
        switch term {
        case "purgeable", "cache":
            target = .reusable
        case "available":
            target = .available
        default:
            target = .used
        }

        withAnimation(.easeInOut(duration: 0.18)) {
            identityFocus = identityFocus == target ? .total : target
        }
    }

    private func vmStatGridCell(
        _ term: String,
        value: String,
        color: Color,
        isHeader: Bool
    ) -> some View {
        let focused = identityFocus.vmStatTerms.contains(term)
        let foreground: Color = isHeader
            ? (focused ? identityFocus.color : .secondary)
            : color

        return Text(value)
            .font(isHeader ? .caption : .system(.body, design: .monospaced))
            .fontWeight(isHeader ? (focused ? .semibold : .medium) : .regular)
            .foregroundStyle(foreground)
            .padding(.horizontal, 3)
            .padding(.vertical, 1)
            .background {
                if focused {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(identityFocus.color.opacity(0.14))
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
                    vmStatGridCell("hardware", value: "hardware", color: .secondary, isHeader: true)
                    vmStatGridCell("wired", value: "wired", color: .secondary, isHeader: true)
                    vmStatGridCell("compressed", value: "compressed", color: .secondary, isHeader: true)
                    vmStatGridCell("active", value: "active", color: .secondary, isHeader: true)
                    vmStatGridCell("inactive", value: "inactive", color: .secondary, isHeader: true)
                    vmStatGridCell("spec", value: "spec", color: .secondary, isHeader: true)
                    vmStatGridCell("free", value: "free", color: .secondary, isHeader: true)
                    vmStatGridCell("throt", value: "throt", color: .secondary, isHeader: true)
                }

                GridRow {
                    vmStatGridCell("hardware", value: h(m.hardwareKB), color: .secondary, isHeader: false)
                    vmStatGridCell("wired", value: h(m.wiredKB), color: .secondary, isHeader: false)
                    vmStatGridCell("compressed", value: h(m.compOccupiedKB), color: .secondary, isHeader: false)
                    vmStatGridCell("active", value: h(m.activeKB), color: .secondary, isHeader: false)
                    vmStatGridCell("inactive", value: h(m.inactiveKB), color: .secondary, isHeader: false)
                    vmStatGridCell("spec", value: h(m.speculativeKB), color: .secondary, isHeader: false)
                    vmStatGridCell("free", value: h(m.freeKB), color: .green, isHeader: false)
                    vmStatGridCell("throt", value: h(m.throttledKB), color: .green, isHeader: false)
                }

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
            .animation(.easeInOut(duration: 0.18), value: identityFocus)
        }
    }

    // MARK: - Processes Page

    private var processesPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(settings.text("Top Processes", zh: "内存占用前列"))
                            .font(.headline)
                        Image(systemName: "info.circle")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .help(
                                settings.text(
                                    "Shows the top \(vm.processLimit) processes by phys_footprint, Activity Monitor's memory size. It includes compressed and swapped dirty pages, so it can be much larger than RSS. Helper processes inside the same app are merged.",
                                    zh: "按物理占用（phys_footprint）列出前 \(vm.processLimit) 个进程；这是“活动监视器”使用的内存口径，包含已压缩和已换出的脏页，因此可能远高于 RSS。同一应用的辅助进程会合并显示。"
                                )
                            )
                        Spacer()
                        if vm.isLocked {
                            Label(settings.text("Locked", zh: "已锁定"), systemImage: "lock.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                    if let updated = processUpdatedText {
                        Text(updated)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                HStack(spacing: 16) {
                    Picker(settings.text("Group by", zh: "分组方式"), selection: processGroupBinding) {
                        Text(settings.text("App", zh: "应用")).tag(ProcessGrouping.auto)
                        Text(settings.text("Command", zh: "命令")).tag(ProcessGrouping.cmd)
                        Text(settings.text("Process", zh: "进程")).tag(ProcessGrouping.none)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(maxWidth: 360)

                    Spacer(minLength: 12)

                    HStack(spacing: 8) {
                        Text("phys_footprint")
                            .font(.callout)
                            .foregroundStyle(vm.processUseRSS ? .secondary : .primary)

                        Toggle("", isOn: processUseRSSBinding)
                            .labelsHidden()
                            .toggleStyle(.switch)

                        Text("RSS")
                            .font(.callout)
                            .foregroundStyle(vm.processUseRSS ? .primary : .secondary)
                    }
                    .help(
                        settings.text(
                            "phys_footprint includes compressed and swapped dirty pages and can be much larger than RSS. RSS counts only pages currently resident in memory.",
                            zh: "phys_footprint 包含已压缩和已换出的脏页，可能远高于 RSS；RSS 只统计当前驻留在内存中的页。"
                        )
                    )

                    Toggle(isOn: processPreciseBinding) {
                        Text(settings.text("Precise", zh: "精确"))
                            .font(.callout)
                    }
                    .toggleStyle(.switch)
                    .disabled(vm.processUseRSS)
                    .opacity(vm.processUseRSS ? 0.45 : 1)
                    .help(
                        settings.text(
                            "Call footprint for multi-process groups to deduplicate shared memory. More accurate, but slower. Not used in RSS mode.",
                            zh: "对多进程分组调用 footprint 去除共享内存重复计算。更准确，但速度较慢；RSS 模式下不生效。"
                        )
                    )
                }

                if vm.processes.isEmpty {
                    if vm.processesUpdated == nil {
                        ProgressView(settings.text("Collecting...", zh: "正在采集…"))
                            .frame(maxWidth: .infinity, minHeight: 180)
                    } else {
                        Text(settings.text("No processes", zh: "没有进程"))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 180)
                    }
                } else {
                    processTable(vm.processes)
                }
            }
            .padding()
        }
        .onAppear {
            vm.updateProcessUseRSS(settings.processUseRSS)
            vm.updateProcessPrecise(settings.processPrecise)
            vm.updateProcessLimit(settings.processTopCount)
            vm.setProcessCollection(true)
        }
        .onChange(of: settings.processTopCount) { _, newValue in
            vm.updateProcessLimit(newValue)
        }
        .onDisappear { vm.setProcessCollection(false) }
    }

    private var processGroupBinding: Binding<ProcessGrouping> {
        Binding(
            get: { vm.processGroup },
            set: { vm.updateProcessGroup($0) }
        )
    }

    private var processUseRSSBinding: Binding<Bool> {
        Binding(
            get: { settings.processUseRSS },
            set: { value in
                settings.processUseRSS = value
                vm.updateProcessUseRSS(value)
            }
        )
    }

    private var processPreciseBinding: Binding<Bool> {
        Binding(
            get: { settings.processPrecise },
            set: { value in
                settings.processPrecise = value
                vm.updateProcessPrecise(value)
            }
        )
    }

    private func processTable(_ processes: [ProcessUsage]) -> some View {
        let totalKB = max(vm.info?.totalKB ?? 0, 1)

        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("#")
                    .frame(width: 20, alignment: .trailing)
                Text(vm.processUseRSS ? "RSS" : "MEM")
                    .frame(width: 76, alignment: .trailing)
                Text("SHARE")
                    .frame(width: 48, alignment: .trailing)
                Text("CNT")
                    .frame(width: 36, alignment: .trailing)
                Text("ELAPSED")
                    .frame(width: 96, alignment: .trailing)
                Text("PROCESS")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .padding(.vertical, 6)

            Divider()

            ForEach(Array(processes.enumerated()), id: \.element.id) { index, process in
                HStack(spacing: 12) {
                    Text("\(index + 1)")
                        .frame(width: 20, alignment: .trailing)
                        .foregroundStyle(.tertiary)
                    Text(h(process.memoryKB))
                        .frame(width: 76, alignment: .trailing)
                        .foregroundStyle(processMemoryColor(process.memoryKB))
                    Text(share(process.memoryKB, totalKB: totalKB))
                        .frame(width: 48, alignment: .trailing)
                        .foregroundStyle(.secondary)
                    Text("\(process.processCount)")
                        .frame(width: 36, alignment: .trailing)
                        .foregroundStyle(.secondary)
                    Text(process.elapsed)
                        .frame(width: 96, alignment: .trailing)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text(process.name)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .font(.system(.body, design: .monospaced))
                .padding(.vertical, 5)
                .help(processTooltip(process))

                if index < processes.count - 1 {
                    Divider().opacity(0.5)
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.regularMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private func share(_ memoryKB: UInt64, totalKB: UInt64) -> String {
        guard totalKB > 0 else { return "—" }
        let percent = Double(memoryKB) / Double(totalKB) * 100
        if percent > 0, percent < 0.1 { return "<0.1%" }
        return String(format: "%.1f%%", percent)
    }

    private func processTooltip(_ process: ProcessUsage) -> String {
        let pidList = process.pids.map(String.init).joined(separator: ", ")
        return "\(process.command)\nPIDs: \(pidList)"
    }

    private func processMemoryColor(_ kb: UInt64) -> Color {
        let mb = Double(kb) / 1024
        if mb >= 1024 { return .red }
        if mb >= 500 { return .purple }
        if mb >= 100 { return .orange }
        return .green
    }

    private var processUpdatedText: String? {
        guard let updated = vm.processesUpdated else { return nil }
        let time = updated.formatted(date: .omitted, time: .standard)
        return "\(settings.text("Updated", zh: "更新于")) \(time)"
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

                    compressorTable(m)

                    Divider()

                    reclaimTable(m)

                    Divider()

                    cumulativeTable(m)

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

    // MARK: - Details Page

    /// A single-page mirror of the CLI's `free -e` output.
    ///
    /// The rows use the same grouping and labels as `shell/free.sh --expert`
    /// so the GUI and command line can be compared without switching mental
    /// models.
    private var expertPage: some View {
        ScrollView {
            if let m = vm.info {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(settings.text("Details", zh: "详细"))
                            .font(.headline)
                        Spacer()
                        if !updatedSuffix.isEmpty {
                            Text(updatedSuffix)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if vm.isLocked {
                            Label(settings.text("Locked", zh: "已锁定"), systemImage: "lock.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }

                    Divider()

                    expertMemorySection(m)

                    Divider()

                    expertDetailSection(m)

                    Divider()

                    expertVMStatSection(m)

                    Divider()

                    expertCompressionSection(m)

                    Divider()

                    expertCompressorSection(m)

                    Divider()

                    expertDiskSection(m)

                    Divider()

                    expertPageQueueSection(m)

                    Divider()

                    expertMiscSection(m)

                    Divider()

                    expertFaultsSection(m)
                }
                .padding()
            } else {
                ProgressView(settings.text("Collecting...", zh: "正在采集…"))
            }
        }
    }

    private func expertMemorySection(_ m: MemoryInfo) -> some View {
        Grid(alignment: .trailing, horizontalSpacing: 16, verticalSpacing: 4) {
            GridRow {
                Text("")
                    .gridColumnAlignment(.leading)
                Text("total")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                Text("used")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                Text("reusable")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                Text("")
            }

            GridRow {
                Text("Mem:")
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(.cyan)
                    .gridColumnAlignment(.leading)
                Text(h(m.totalKB))
                    .font(.system(.body, design: .monospaced).weight(.semibold))
                    .foregroundStyle(.primary)
                    .help(settings.text("Physical memory installed.", zh: "已安装的物理内存。"))
                Text(h(m.usedKB))
                    .font(.system(.body, design: .monospaced).weight(.semibold))
                    .foregroundStyle(.red)
                    .help(settings.text("Total minus reusable memory.", zh: "总量减去可回收内存。"))
                Text(h(m.reusableKB))
                    .font(.system(.body, design: .monospaced).weight(.semibold))
                    .foregroundStyle(.green)
                    .help(settings.text("Purgeable plus cache plus available.", zh: "purgeable、cache 与 available 之和。"))
                Text("(=purgeable + cache + available)")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .gridColumnAlignment(.leading)
            }

            GridRow {
                Text("Swap:")
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(.cyan)
                    .gridColumnAlignment(.leading)
                Text(h(m.swapTotalKB))
                    .font(.system(.body, design: .monospaced))
                    .help(settings.text("Total swap space.", zh: "Swap 总量。"))
                Text(h(m.swapUsedKB))
                    .font(.system(.body, design: .monospaced))
                    .help(settings.text("Swap currently in use.", zh: "当前已使用的 Swap。"))
                Text(h(m.swapFreeKB))
                    .font(.system(.body, design: .monospaced))
                    .help(settings.text("Swap currently free.", zh: "当前可用的 Swap。"))
                Text("")
            }
        }
    }

    private func expertDetailSection(_ m: MemoryInfo) -> some View {
        expertRowTable(
            title: settings.text("Detail (logic layer)", zh: "Detail（逻辑层）"),
            label: "Detail:",
            headers: ["hardware", "wired", "compressed", "app", "purgeable", "cache", "available"],
            values: [
                h(m.hardwareKB), h(m.kernelKB), h(m.compressedKB), h(m.appKB),
                h(m.purgeableKB), h(m.cacheKB), h(m.availableKB),
            ],
            colors: [.red.opacity(0.6), .red, .red, .red, .green, .green, .green],
            helps: [
                settings.text("Hardware reserved: hw.memsize − hw.memsize_usable.", zh: "硬件保留：hw.memsize − hw.memsize_usable。"),
                settings.text("Wired kernel pages that cannot be swapped or compressed.", zh: "内核锁定的 wired 页，不可换出或压缩。"),
                settings.text("Physical memory currently occupied by the compressor.", zh: "压缩器当前占用的物理内存。"),
                settings.text("Application working set: anonymous − purgeable.", zh: "应用工作集：anonymous − purgeable。"),
                settings.text("Pages the system can purge under memory pressure.", zh: "内存压力下系统可清除的页。"),
                settings.text("File-backed cache pages.", zh: "由文件支持的缓存页。"),
                settings.text("Free plus throttled pages.", zh: "free 与 throt 页之和。"),
            ]
        )
    }

    private func expertVMStatSection(_ m: MemoryInfo) -> some View {
        expertRowTable(
            title: settings.text("vm_stat (physical layer)", zh: "vm_stat（物理层）"),
            label: "vm_stat",
            headers: ["hardware", "wired", "compressed", "active", "inactive", "spec", "free", "throt"],
            values: [
                h(m.hardwareKB), h(m.wiredKB), h(m.compOccupiedKB), h(m.activeKB),
                h(m.inactiveKB), h(m.speculativeKB), h(m.freeKB), h(m.throttledKB),
            ],
            colors: [.secondary, .secondary, .secondary, .secondary, .secondary, .secondary, .green, .green],
            helps: [
                settings.text("Hardware reserved memory.", zh: "硬件保留内存。"),
                settings.text("Pages locked by the kernel.", zh: "内核锁定的页。"),
                settings.text("Pages occupied by the compressor.", zh: "压缩器占用的页。"),
                settings.text("Pages recently used.", zh: "最近被访问的活跃页。"),
                settings.text("Pages not recently used but still resident.", zh: "近期未访问但仍在内存中的页。"),
                settings.text("Pages read ahead from disk but not yet used.", zh: "从磁盘预读、尚未使用的页。"),
                settings.text("Completely free pages.", zh: "完全空闲的页。"),
                settings.text("Pages whose I/O is throttled.", zh: "I/O 被节流的页。"),
            ]
        )
    }

    private func expertCompressionSection(_ m: MemoryInfo) -> some View {
        expertRowTable(
            title: settings.text("Memory compression", zh: "内存压缩"),
            label: "",
            headers: ["compressed", "original", "ratio", "saved"],
            values: [h(m.compOccupiedKB), h(m.compStoredKB), "\(m.compRatio)%", h(m.compSavedKB)],
            colors: [.secondary, .secondary, .secondary, .green],
            helps: [
                settings.text("Physical memory used by the compressor.", zh: "压缩器使用的物理内存。"),
                settings.text("Original uncompressed size of the data in the compressor.", zh: "压缩器中数据的原始未压缩大小。"),
                settings.text("Occupied ÷ original. Lower means better compression.", zh: "占用 ÷ 原始大小；越低表示压缩效果越好。"),
                settings.text("Original minus occupied, i.e. memory saved by compression.", zh: "原始大小减去占用大小，即压缩节省的内存。"),
            ]
        )
    }

    private func expertCompressorSection(_ m: MemoryInfo) -> some View {
        expertRowTable(
            title: settings.text("Compressor (sysctl)", zh: "压缩器（sysctl）"),
            label: "comp:",
            headers: ["acc-out", "acc-in", "acc-ratio", "decompress", "pool-limit"],
            values: [
                h(m.compOutputKB), h(m.compInputKB), "\(m.compAccRatio)%",
                h(m.decompressedKB), h(m.compPoolKB),
            ],
            helps: [
                settings.text("Compressed bytes produced since boot.", zh: "自启动以来压缩器输出的字节数。"),
                settings.text("Bytes submitted to the compressor since boot.", zh: "自启动以来提交给压缩器的字节数。"),
                settings.text("Accumulated output ÷ input. Lower is better.", zh: "累计输出 ÷ 输入；越低越好。"),
                settings.text("Pages decompressed since boot, shown as bytes.", zh: "自启动以来解压的页数，按字节显示。"),
                settings.text("Compressor pool size limit.", zh: "压缩器内存池上限。"),
            ]
        )
    }

    private func expertDiskSection(_ m: MemoryInfo) -> some View {
        expertRowTable(
            title: settings.text("Disk and swap I/O", zh: "磁盘与 Swap I/O"),
            label: "disk:",
            headers: ["page-in", "page-out", "swap-in", "swap-out"],
            values: [h(m.pageInsKB), h(m.pageOutsKB), h(m.swapInsKB), h(m.swapOutsKB)],
            helps: [
                settings.text("Pages read from disk since boot.", zh: "自启动以来从磁盘读入的页。"),
                settings.text("Pages written to disk since boot.", zh: "自启动以来写入磁盘的页。"),
                settings.text("Pages swapped in since boot.", zh: "自启动以来换入的页。"),
                settings.text("Pages swapped out since boot.", zh: "自启动以来换出的页。"),
            ]
        )
    }

    private func expertPageQueueSection(_ m: MemoryInfo) -> some View {
        expertRowTable(
            title: settings.text("Reclaim pipeline (sysctl)", zh: "回收管线（sysctl）"),
            label: "pageq:",
            headers: ["pageable-I", "reusable", "cleaned", "cache-min", "free-target", "free-want"],
            values: [
                h(m.pageableInternalKB), h(m.reusablePagesKB), h(m.cleanedKB),
                h(m.fileCacheMinKB), h(m.pageFreeTargetKB), "\(m.freeWanted)",
            ],
            helps: [
                settings.text("Pageable internal pages tracked by the VM.", zh: "虚拟内存跟踪的可分页内部页。"),
                settings.text("Pages currently considered reusable.", zh: "当前被视为可复用的页。"),
                settings.text("Pages already cleaned for reuse.", zh: "已清理、可供复用的页。"),
                settings.text("Minimum file-cache watermark.", zh: "文件缓存的最小水位线。"),
                settings.text("Free-page target maintained by the VM.", zh: "虚拟内存维持的空闲页目标。"),
                settings.text("Number of free pages currently wanted (a count, not bytes).", zh: "当前需要的空闲页数量（计数，不是字节）。"),
            ]
        )
    }

    private func expertMiscSection(_ m: MemoryInfo) -> some View {
        expertRowTable(
            title: settings.text("Miscellaneous counters", zh: "杂项计数器"),
            label: "misc:",
            headers: ["shared-reg", "realtime", "reactiv", "purged"],
            values: [h(m.sharedRegionKB), h(m.realtimeKB), h(m.reactivatedKB), h(m.purgedKB)],
            helps: [
                settings.text("Shared-region pages.", zh: "共享区域页。"),
                settings.text("Realtime pages reserved for time-critical work.", zh: "为实时任务预留的页。"),
                settings.text("Inactive pages reactivated since boot, shown as bytes.", zh: "自启动以来重新激活的非活跃页，按字节显示。"),
                settings.text("Pages purged since boot, shown as bytes.", zh: "自启动以来被清除的页，按字节显示。"),
            ]
        )
    }

    private func expertFaultsSection(_ m: MemoryInfo) -> some View {
        expertRowTable(
            title: settings.text("Faults (event counts)", zh: "缺页（事件计数）"),
            label: "faults:",
            headers: ["tfault", "cow", "zero-fill"],
            values: [countString(m.faults), countString(m.copyOnWrite), countString(m.zeroFilled)],
            helps: [
                settings.text("Address translation faults since boot.", zh: "自启动以来的地址转换错误次数。"),
                settings.text("Copy-on-write faults since boot.", zh: "自启动以来的写时复制次数。"),
                settings.text("Pages zero-filled on demand since boot.", zh: "自启动以来按需清零的页数。"),
            ]
        )
    }

    /// A compact `free -e`-style table: a titled header row followed by one
    /// labelled value row.
    private func expertRowTable(
        title: String,
        label: String,
        headers: [String],
        values: [String],
        colors: [Color] = [],
        helps: [String] = []
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Grid(alignment: .trailing, horizontalSpacing: 16, verticalSpacing: 4) {
                GridRow {
                    Text("")
                    ForEach(headers.indices, id: \.self) { index in
                        Text(headers[index])
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                GridRow {
                    Text(label)
                        .fontWeight(.medium)
                        .foregroundStyle(.secondary)
                        .gridColumnAlignment(.leading)
                    ForEach(values.indices, id: \.self) { index in
                        Text(values[index])
                            .font(.system(.body, design: .monospaced))
                            .foregroundStyle(colors.indices.contains(index) ? colors[index] : .primary)
                            .help(helps.indices.contains(index) ? helps[index] : "")
                    }
                }
            }
        }
    }

    private func countString(_ value: UInt64) -> String {
        if value >= 1_073_741_824 {
            return String(format: "%.1f G", Double(value) / 1_073_741_824)
        }
        if value >= 1_048_576 {
            return String(format: "%.1f M", Double(value) / 1_048_576)
        }
        if value >= 1_024 {
            return String(format: "%.1f K", Double(value) / 1_024)
        }
        return "\(value)"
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

    private func compressorTable(_ m: MemoryInfo) -> some View {
        metricTable(
            title: settings.text("Compressor (sysctl)", zh: "压缩器（sysctl）"),
            caption: settings.text(
                "Byte-level accumulators from vm.compressor_* and decompression page counts.",
                zh: "来自 vm.compressor_* 的字节级累计值以及解压页数。"
            ),
            rows: [
                (
                    "acc-in", h(m.compInputKB),
                    settings.text("Bytes submitted to the compressor since boot.", zh: "自启动以来提交给压缩器的字节数。")
                ),
                (
                    "acc-out", h(m.compOutputKB),
                    settings.text("Bytes produced by the compressor since boot.", zh: "自启动以来压缩器输出的字节数。")
                ),
                (
                    "acc-ratio", "\(m.compAccRatio)%",
                    settings.text("Accumulated output ÷ input. Lower is better.", zh: "累计输出 ÷ 输入；越低越好。")
                ),
                (
                    "pool-limit", h(m.compPoolKB),
                    settings.text("Compressor pool size limit.", zh: "压缩器内存池上限。")
                ),
                (
                    "decompressed", h(m.decompressedKB),
                    settings.text("Pages decompressed since boot, shown as bytes.", zh: "自启动以来解压的页数，按字节显示。")
                ),
            ]
        )
    }

    private func reclaimTable(_ m: MemoryInfo) -> some View {
        metricTable(
            title: settings.text("Reclaim pipeline (sysctl)", zh: "回收管线（sysctl）"),
            caption: settings.text(
                "Watermarks and reclaim counters from vm.page_* and vm.vm_page_* sysctls.",
                zh: "来自 vm.page_* 与 vm.vm_page_* 的回收计数和水位线。"
            ),
            rows: [
                (
                    "pageable internal", h(m.pageableInternalKB),
                    settings.text("Pageable internal pages tracked by the VM.", zh: "虚拟内存跟踪的可分页内部页。")
                ),
                (
                    "reusable pages", h(m.reusablePagesKB),
                    settings.text("Pages currently considered reusable.", zh: "当前被视为可复用的页。")
                ),
                (
                    "cleaned", h(m.cleanedKB),
                    settings.text("Pages already cleaned for reuse.", zh: "已清理、可供复用的页。")
                ),
                (
                    "cache minimum", h(m.fileCacheMinKB),
                    settings.text("Minimum file-cache watermark.", zh: "文件缓存的最小水位线。")
                ),
                (
                    "free target", h(m.pageFreeTargetKB),
                    settings.text("Free-page target maintained by the VM.", zh: "虚拟内存维持的空闲页目标。")
                ),
                (
                    "free wanted", "\(m.freeWanted)",
                    settings.text("Number of free pages currently wanted.", zh: "当前需要的空闲页数量。")
                ),
                (
                    "shared region", h(m.sharedRegionKB),
                    settings.text("Shared-region pages.", zh: "共享区域页。")
                ),
                (
                    "realtime", h(m.realtimeKB),
                    settings.text("Realtime pages reserved for time-critical work.", zh: "为实时任务预留的页。")
                ),
            ]
        )
    }

    private func cumulativeTable(_ m: MemoryInfo) -> some View {
        metricTable(
            title: settings.text("Cumulative I/O and page lifecycle", zh: "累计 I/O 与页面生命周期"),
            caption: settings.text(
                "Sizes accumulated since boot; these are totals, not current usage.",
                zh: "自启动以来累计的大小；这些是总量，不是当前占用。"
            ),
            rows: [
                (
                    "page-in", h(m.pageInsKB),
                    settings.text("Pages read from disk since boot.", zh: "自启动以来从磁盘读入的页。")
                ),
                (
                    "page-out", h(m.pageOutsKB),
                    settings.text("Pages written to disk since boot.", zh: "自启动以来写入磁盘的页。")
                ),
                (
                    "swap-in", h(m.swapInsKB),
                    settings.text("Pages swapped in since boot.", zh: "自启动以来换入的页。")
                ),
                (
                    "swap-out", h(m.swapOutsKB),
                    settings.text("Pages swapped out since boot.", zh: "自启动以来换出的页。")
                ),
                (
                    "reactivated", h(m.reactivatedKB),
                    settings.text("Inactive pages reactivated since boot, shown as bytes.", zh: "自启动以来重新激活的非活跃页，按字节显示。")
                ),
                (
                    "purged", h(m.purgedKB),
                    settings.text("Pages purged since boot, shown as bytes.", zh: "自启动以来被清除的页，按字节显示。")
                ),
            ]
        )
    }

    private func metricTable(
        title: String,
        caption: String? = nil,
        rows: [(String, String, String)]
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
                        Text(row.1)
                            .monospacedDigit()
                            .frame(minWidth: 120, alignment: .trailing)
                    }
                    .font(.system(.body, design: .monospaced))
                    .help(row.2)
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

    /// Short mapping between Activity Monitor's memory panel and SwiftFree's
    /// Overview / Detail fields.
    private var activityMonitorSummary: String {
        settings.text(
            "Activity Monitor\nPhysical Memory → Total\nMemory Used ≈ Used\nCached Files ≈ cache\nSwap Used → Swap Used\n\nDetail\napp → App Memory\nwired → Wired Memory\ncompressed → Compressed",
            zh: "活动监视器\n物理内存 → 总量\n已使用内存 ≈ 已用\n已缓存文件 ≈ cache\n已使用的交换 → Swap 已用\n\nDetail\napp → App 内存\nwired → 联动内存\ncompressed → 被压缩"
        )
    }

    private func sectionTitle(_ section: AppSection) -> String {
        switch section {
        case .overview:
            return settings.text("Overview", zh: "概览")
        case .processes:
            return settings.text("Processes", zh: "进程")
        case .vmStat:
            return "vm_stat"
        case .expert:
            return settings.text("Details", zh: "详细")
        }
    }

    private func h(_ kb: UInt64) -> String {
        MemoryInfo.humanReadable(kb)
    }

    private func memCard(_ label: String, _ kb: UInt64, color: Color, selected: Bool = false) -> some View {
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
                .strokeBorder(
                    selected ? Color.accentColor : Color.primary.opacity(0.08),
                    lineWidth: selected ? 2 : 1
                )
        )
    }

    private func usageColor(_ pct: Double) -> Color {
        if pct > 80 { return .red }
        if pct > 50 { return .yellow }
        return .green
    }
}
