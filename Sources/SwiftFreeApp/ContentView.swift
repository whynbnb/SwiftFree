import SwiftUI
import SwiftFreeCore

struct ContentView: View {
    @StateObject private var vm = MemoryViewModel()

    var body: some View {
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
                Divider()
                // ─── Controls ─────────────────────────────────
                controlsSection
            }
            .padding()
        }
        .frame(minWidth: 600, minHeight: 500)
        .onAppear { vm.startMonitoring() }
        .onDisappear { vm.stopMonitoring() }
    }

    // MARK: - Overview
    @ViewBuilder
    private var overviewSection: some View {
        if let m = vm.info {
            VStack(alignment: .leading, spacing: 12) {
                Text("Memory Overview").font(.headline)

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
                            .fill(Color.gray.opacity(0.2))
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

    // MARK: - Controls
    private var controlsSection: some View {
        HStack {
            Text("Refresh interval:")
            Picker("", selection: $vm.interval) {
                Text("1s").tag(1.0 as TimeInterval)
                Text("2s").tag(2.0 as TimeInterval)
                Text("5s").tag(5.0 as TimeInterval)
                Text("10s").tag(10.0 as TimeInterval)
            }
            .pickerStyle(.segmented)
            .frame(width: 200)
            .onChange(of: vm.interval) { newVal in
                vm.updateInterval(newVal)
            }

            Spacer()

            Button("Refresh Now") {
                vm.refresh()
            }
        }
    }

    // MARK: - Helpers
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
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.1)))
    }

    private func usageColor(_ pct: Double) -> Color {
        if pct > 80 { return .red }
        if pct > 50 { return .yellow }
        return .green
    }
}
