import SwiftUI
import SwiftFreeCore

/// Sidebar sections of the main window.
///
/// New monitors can be added as additional cases; the split view and the
/// sidebar list pick them up automatically.
enum AppSection: String, CaseIterable, Identifiable {
    case overview

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "Overview"
        }
    }

    var systemImage: String {
        switch self {
        case .overview: return "gauge"
        }
    }
}

struct ContentView: View {
    @ObservedObject var vm: MemoryViewModel
    @State private var selection: AppSection? = .overview

    var body: some View {
        NavigationSplitView {
            List(AppSection.allCases, selection: $selection) { section in
                Label(section.title, systemImage: section.systemImage)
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
                                Label(intervalMenuTitle(value), systemImage: "checkmark")
                            } else {
                                Text(intervalMenuTitle(value))
                            }
                        }
                    }
                } label: {
                    Label(intervalShortTitle(vm.interval), systemImage: "timer")
                        .labelStyle(.titleAndIcon)
                }
                .help("Refresh interval")
            }

            ToolbarItem(placement: .primaryAction) {
                Button {
                    vm.toggleLock()
                } label: {
                    Label(
                        vm.isLocked ? "Unlock" : "Lock",
                        systemImage: vm.isLocked ? "lock.fill" : "lock.open"
                    )
                }
                .help(vm.isLocked ? "Resume automatic refresh" : "Pause automatic refresh")
            }

            ToolbarItem(placement: .primaryAction) {
                Button {
                    vm.refresh()
                } label: {
                    Label("Refresh Now", systemImage: "arrow.clockwise")
                }
                .help("Refresh now")
            }
        }
    }

    @ViewBuilder
    private var detailView: some View {
        switch selection ?? .overview {
        case .overview:
            dashboard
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
                    Text("Memory Overview").font(.headline)
                    Spacer()
                    if vm.isLocked {
                        Label("Locked", systemImage: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                HStack(spacing: 20) {
                    memCard("Total", m.totalKB, color: .primary)
                    memCard("Used", m.usedKB, color: usageColor(m.usedPercent))
                    memCard("Reusable", m.reusableKB, color: .green)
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
                    memCard("Swap Total", m.swapTotalKB, color: .primary)
                    memCard("Swap Used", m.swapUsedKB, color: m.swapUsedPercent > 50 ? .red : .secondary)
                    memCard("Swap Free", m.swapFreeKB, color: .green)
                }
            }
        } else {
            ProgressView("Collecting...")
        }
    }

    // MARK: - Detail
    @ViewBuilder
    private var detailSection: some View {
        if let m = vm.info {
            VStack(alignment: .leading, spacing: 8) {
                Text("Detail (Logic Layer)").font(.headline)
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
                Text("vm_stat (Physical Layer)").font(.headline)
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
                Text("Memory Compression").font(.headline)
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

    // MARK: - Helpers
    private func intervalShortTitle(_ interval: TimeInterval) -> String {
        "\(Int(interval))s"
    }

    private func intervalMenuTitle(_ interval: TimeInterval) -> String {
        interval == 1 ? "1 second" : "\(Int(interval)) seconds"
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
