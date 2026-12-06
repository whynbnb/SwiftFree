import SwiftUI
import SwiftFreeCore

/// Tabs in the Help window.
private enum HelpTab: String, CaseIterable, Identifiable {
    case quickStart
    case model
    case processes
    case diagnose

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .quickStart: return "sparkles"
        case .model: return "square.stack.3d.up"
        case .processes: return "list.number"
        case .diagnose: return "stethoscope"
        }
    }

    func title(chinese: Bool) -> String {
        switch self {
        case .quickStart: return chinese ? "快速上手" : "Quick Start"
        case .model: return chinese ? "内存模型" : "Memory Model"
        case .processes: return chinese ? "进程口径" : "Processes"
        case .diagnose: return chinese ? "排查建议" : "Diagnose"
        }
    }
}

/// A short, task-oriented guide to the numbers SwiftFree shows.
///
/// The content is intentionally concise and macOS-focused: it explains how to
/// read the dashboard, what the kernel counters mean, how process memory is
/// measured, and when high usage actually deserves attention.
struct HelpView: View {
    @ObservedObject var settings: AppSettings
    @State private var tab: HelpTab = .quickStart

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()

            TabView(selection: $tab) {
                quickStartTab
                    .tabItem {
                        Label(HelpTab.quickStart.title(chinese: settings.isChinese), systemImage: HelpTab.quickStart.icon)
                    }
                    .tag(HelpTab.quickStart)

                modelTab
                    .tabItem {
                        Label(HelpTab.model.title(chinese: settings.isChinese), systemImage: HelpTab.model.icon)
                    }
                    .tag(HelpTab.model)

                processesTab
                    .tabItem {
                        Label(HelpTab.processes.title(chinese: settings.isChinese), systemImage: HelpTab.processes.icon)
                    }
                    .tag(HelpTab.processes)

                diagnoseTab
                    .tabItem {
                        Label(HelpTab.diagnose.title(chinese: settings.isChinese), systemImage: HelpTab.diagnose.icon)
                    }
                    .tag(HelpTab.diagnose)
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)

            Divider()

            footer
        }
        .frame(width: 700, height: 560)
        .navigationTitle(settings.text("Help", zh: "帮助"))
    }

    // MARK: - Chrome

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "memorychip")
                .font(.system(size: 26, weight: .regular))
                .foregroundStyle(.tint)

            VStack(alignment: .leading, spacing: 2) {
                Text(settings.text("SwiftFree Help", zh: "SwiftFree 帮助"))
                    .font(.title2.weight(.semibold))
                Text(
                    settings.text(
                        "A short guide to reading memory on macOS.",
                        zh: "一份读懂 macOS 内存的简明指南。"
                    )
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Text(settings.text("Reference", zh: "参考"))
                .foregroundStyle(.secondary)
            Link("x-cmd free", destination: URL(string: "https://free.x-cmd.com")!)
            Spacer()
            Text(settings.text("Read-only · no root", zh: "只读 · 无需 root"))
                .foregroundStyle(.tertiary)
        }
        .font(.caption)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    // MARK: - Quick start

    private var quickStartTab: some View {
        helpScroll {
            section("Read the screen in three steps", zh: "三步读懂一屏") {
                stepRow(
                    1,
                    titleEN: "Mem / Swap",
                    titleZH: "Mem / Swap",
                    detailEN: "Check whether memory is sufficient. Reusable is memory the system can take back — not free RAM.",
                    detailZH: "先判断内存是否够用。Reusable 是系统能收回的内存，并不等于空闲内存。"
                )
                stepRow(
                    2,
                    titleEN: "Details",
                    titleZH: "Details",
                    detailEN: "See where memory went, plus compressor, reclaim, disk, and fault counters. This page mirrors free -e; hover a value for its definition.",
                    detailZH: "看内存去了哪里，以及压缩器、回收队列、磁盘与缺页计数。此页对应 free -e，悬停数值可看解释。"
                )
                stepRow(
                    3,
                    titleEN: "vm_stat",
                    titleZH: "vm_stat",
                    detailEN: "Drop to the kernel's raw page counters only when you need to verify or debug.",
                    detailZH: "需要核对或调试时，再下钻到内核的原始页计数。"
                )
            }

            section("Everyday actions", zh: "常用操作") {
                bullet(
                    "The snapshot refreshes every 2 seconds by default. The timer menu switches to 1, 2, 5, or 10 seconds.",
                    "默认每 2 秒刷新一次。计时器菜单可切换为 1、2、5 或 10 秒。"
                )
                bullet(
                    "Lock pauses automatic refresh; Refresh Now still updates once. The menu bar number and colour follow the same metric, chosen in Settings: memory usage or memory pressure.",
                    "锁定会暂停自动刷新，立即刷新仍可手动更新一次。菜单栏的数字与颜色使用同一口径，可在设置中选择：内存占用或内存压力。"
                )
                bullet(
                    "The More menu exports JSON, saves a screenshot, and copies a short summary.",
                    "更多菜单可导出 JSON、保存截图，或复制一段简短摘要。"
                )
                bullet(
                    "Settings (⌘,) controls language, theme, process row count, display sections, and the menu bar icon and metric.",
                    "设置（⌘,）可调整语言、主题、进程行数、显示区块，以及菜单栏图标与口径。"
                )
                bullet(
                    "Usage bars are green up to 50%, yellow to 80%, then red. Process rows step through green, orange, purple, and red at 100 MiB, 500 MiB, and 1 GiB.",
                    "使用率条在 50% 以内为绿色，50–80% 为黄色，之后转红。进程行在 100 MiB、500 MiB 和 1 GiB 处依次变为绿、橙、紫、红。"
                )
                bullet(
                    "In Detail, switch the identity picker, click a value, or click the Total / Used / Reusable card to show its equation and highlight the matching columns.",
                    "在 Detail 中切换恒等关系分段控件、点击数值，或点击概览中的总量 / 已用 / 可回收卡片，即可显示对应方程并高亮相关列。"
                )
            }

            callout(
                "High Used does not automatically mean trouble. Read it together with Reusable, Compressed, and the pressure indicator.",
                "已用内存高不一定有问题。要结合可回收、压缩占用和内存压力一起看。"
            )
        }
    }

    // MARK: - Model

    private var modelTab: some View {
        helpScroll {
            Text(
                settings.text(
                    "macOS has no free command. Memory is counted in pages and shaped by the compressor, so SwiftFree keeps a three-layer view of one snapshot.",
                    zh: "macOS 没有 free 命令，内存按页计数并受压缩器影响。SwiftFree 用同一份快照整理成可互相核对的三层视图。"
                )
            )
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            section("Detail fields", zh: "Detail 字段") {
                definition("hardware", color: .red.opacity(0.6), en: "Reserved by firmware, GPU, and EFI; the OS cannot use or free it.", zh: "被固件、GPU、EFI 预留，操作系统无法使用，也无法释放。")
                definition("wired", color: .red, en: "Kernel and locked memory. It cannot be compressed or swapped.", zh: "内核与锁定内存，不能被压缩或换出。")
                definition("compressed", color: .red, en: "Physical pages held by the memory compressor.", zh: "内存压缩器占用的物理页；已压缩但仍占用内存。")
                definition("app", color: .red, en: "Anonymous app memory, excluding purgeable pages. Its reclaimable part cannot be separated reliably, so it stays in Used.", zh: "应用的匿名内存，不含可清除页。可回收部分无法可靠区分，因此仍计入已用。")
                definition("purgeable", color: .green, en: "Pages apps mark as disposable under pressure.", zh: "应用标记为可在压力下清除的页。")
                definition("cache", color: .green, en: "File-backed cache that macOS can reclaim on demand.", zh: "文件缓存，macOS 可按需回收。")
                definition("available", color: .green, en: "Free plus throttled pages: immediately allocatable.", zh: "空闲页加节流页，可立即分配。")
            }

            section("Identities", zh: "恒等关系") {
                identityCard

                Text(
                    settings.text(
                        "Counters are sampled at slightly different moments, so cross-layer checks can differ by 1–2%. Used is total − reusable, so it excludes reclaimable cache — unlike Linux free's used.",
                        zh: "各计数器采集时间略有先后，跨层核对通常会有 1–2% 的偏差。已用 = 总量 − 可回收，已排除可回收缓存，与 Linux free 的 used 不同。"
                    )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            section("Compression and swap", zh: "压缩与 Swap") {
                bullet(
                    "Cold pages are compressed in RAM instead of always being written to disk. ratio = occupied ÷ stored (lower is better); saved = stored − occupied.",
                    "不活跃的页会先在内存中压缩，而不是全部写入磁盘。ratio = occupied ÷ stored（越低越好）；saved = stored − occupied。"
                )
                bullet(
                    "Swap is the overflow written to disk. Light use is normal; sustained growth together with warning or critical pressure is the signal to reduce load.",
                    "Swap 是写入磁盘的溢出部分。少量使用正常；持续增长并伴随警告或严重压力时，才需要降低负载。"
                )
                bullet(
                    "Compressed is still RAM, swap is disk, and neither is the same as free memory.",
                    "compressed 仍占用内存，swap 占用磁盘，两者都不等于空闲内存。"
                )
            }

            section("vm_stat layer", zh: "vm_stat 原始层") {
                Text(
                    settings.text(
                        "The same memory by page state: active (recent), inactive (resident but cold), spec (read-ahead), free, and throt (I/O throttled). wired, compressed, and hardware are shared with Detail.",
                        zh: "同一份内存按页状态拆分：active（最近访问）、inactive（驻留但暂冷）、spec（预读）、free（空闲）、throt（I/O 节流）。wired、compressed、hardware 与 Detail 相同。"
                    )
                )
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }

            section("Activity Monitor", zh: "活动监视器") {
                Text(
                    settings.text(
                        "Physical Memory → Total. Memory Used ≈ Used. Cached Files ≈ cache. Swap Used → Swap Used. App Memory, Wired Memory, and Compressed map to app, wired, and compressed in Detail.",
                        zh: "物理内存 → 总量；已使用内存 ≈ 已用；已缓存文件 ≈ cache；已使用的交换 → Swap 已用。App 内存、联动内存、被压缩分别对应 Detail 中的 app、wired、compressed。"
                    )
                )
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }

            section("Colours", zh: "颜色") {
                HStack(spacing: 22) {
                    legend(color: .red, en: "Occupied", zh: "已占用")
                    legend(color: .green, en: "Reclaimable or free", zh: "可回收或空闲")
                }
                Text(
                    settings.text(
                        "Red is not an alarm; it only shows what memory is currently held. Green is memory macOS can reclaim without force.",
                        zh: "红色不是警报，只表示当前被占用；绿色是 macOS 可以按需回收的内存。"
                    )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }

    private var identityCard: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("total = used + reusable")
            Text("used ≈ hardware + wired + compressed + app")
            Text("reusable = purgeable + cache + available")
            Text("available = free + throttled")
            Text("app = anonymous − purgeable")
            Text("hardware = total − usable")
        }
        .font(.system(.callout, design: .monospaced))
        .foregroundStyle(.secondary)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Processes

    private var processesTab: some View {
        helpScroll {
            Text(
                settings.text(
                    "The Processes page ranks memory one way and groups rows another. Knowing both answers prevents most misleading comparisons.",
                    zh: "进程页的排序口径和分组方式各自独立。理解这两点，可以避免大多数误读。"
                )
            )
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            section("Two metrics", zh: "两种口径") {
                metricCard(
                    name: "phys_footprint",
                    tagEN: "Default",
                    tagZH: "默认",
                    detailEN: "Activity Monitor's memory size. It includes compressed and swapped dirty pages, so it can be far larger than RSS.",
                    detailZH: "与活动监视器一致。包含已压缩和已换出的脏页，因此可能远高于 RSS。"
                )
                metricCard(
                    name: "RSS",
                    tagEN: "Resident",
                    tagZH: "驻留",
                    detailEN: "Only pages currently in physical memory. Shared pages are counted in every process, so totals can exceed installed RAM.",
                    detailZH: "只统计当前驻留物理内存的页。共享页会被每个进程重复计入，所以总和可能超过物理内存。"
                )
            }

            section("Grouping and precision", zh: "分组与精确") {
                bullet(
                    "Group by app merges helpers into one bundle row; by command merges identical executables; by process shows one row per PID.",
                    "按应用分组会把辅助进程合并为一行；按命令合并相同可执行文件；按进程则每个 PID 一行。"
                )
                bullet(
                    "Precise calls footprint for multi-process groups to deduplicate shared memory. It is slower and has no effect in RSS mode.",
                    "精确模式会对多进程分组调用 footprint 去除共享内存重复计算；速度较慢，RSS 模式下不生效。"
                )
                bullet(
                    "The row count defaults to 15 and can be changed in Settings.",
                    "显示行数默认为 15，可在设置中调整。"
                )
            }

            section("Table columns", zh: "表格列") {
                bullet(
                    "SHARE is the row's share of total memory; CNT is how many processes were merged; ELAPSED is the oldest member. Hover a row for its command and PIDs.",
                    "SHARE 是该行占总内存的比例；CNT 是合并的进程数；ELAPSED 取最早成员。悬停整行可看命令与 PID。"
                )
            }

            callout(
                "Adding up every row usually exceeds physical memory. That is expected: shared libraries and memory regions appear in more than one process.",
                "把所有进程相加通常会超过物理内存，这是正常现象：共享库和共享内存会出现在多个进程中。"
            )
        }
    }

    // MARK: - Diagnose

    private var diagnoseTab: some View {
        helpScroll {
            section("Memory pressure", zh: "内存压力") {
                pressureRow(.normal, range: "0–50%", en: "macOS can satisfy new requests comfortably.", zh: "macOS 能从容满足新的内存请求。")
                pressureRow(.warning, range: "50–66%", en: "Compression and reclaiming are active; watch the trend.", zh: "系统正在压缩和回收内存，关注趋势即可。")
                pressureRow(.critical, range: "66–100%", en: "The system is under real strain and may swap heavily.", zh: "系统承受明显压力，可能在大幅使用 Swap。")

                Text(
                    settings.text(
                        "The level comes from the kernel; the percentage is a companion reading. Pressure says whether new requests can be met, not how much RAM is used.",
                        zh: "等级由内核给出，百分比是配套读数。压力反映能否满足新的内存请求，而不是已用内存的比例。"
                    )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }

            section("What to do", zh: "怎么处理") {
                signalRow(
                    en: "Used is high, but pressure is green and Reusable is healthy.",
                    zh: "已用内存高，但压力为绿色、可回收内存充足。",
                    actionEN: "Do nothing.",
                    actionZH: "无需处理。"
                )
                signalRow(
                    en: "Reusable keeps falling while Compressed keeps rising.",
                    zh: "可回收持续下降，压缩占用持续上升。",
                    actionEN: "Close the largest apps first.",
                    actionZH: "先关闭占用最大的应用。"
                )
                signalRow(
                    en: "Wired stays high for a long time.",
                    zh: "wired 长时间居高不下。",
                    actionEN: "Consider restarting macOS.",
                    actionZH: "考虑重启系统。"
                )
                signalRow(
                    en: "Swap grows together with a warning or critical pressure level.",
                    zh: "Swap 持续增长，同时压力为警告或严重。",
                    actionEN: "Reduce the workload or add RAM.",
                    actionZH: "降低负载，或增加内存。"
                )
                signalRow(
                    en: "Cache and purgeable are large.",
                    zh: "cache 与 purgeable 数值较大。",
                    actionEN: "Leave them alone; macOS reclaims them on demand.",
                    actionZH: "不用管，macOS 会按需回收。"
                )
                signalRow(
                    en: "You are tempted to install a memory cleaner.",
                    zh: "想安装内存清理工具。",
                    actionEN: "Skip it; macOS already reclaims cache.",
                    actionZH: "不必；macOS 已会自动回收缓存。"
                )
            }
        }
    }

    // MARK: - Building blocks

    private func helpScroll<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                content()
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func section<Content: View>(
        _ english: String,
        zh chinese: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(settings.text(english, zh: chinese))
                .font(.headline)
            content()
        }
    }

    private func stepRow(
        _ number: Int,
        titleEN: String,
        titleZH: String,
        detailEN: String,
        detailZH: String
    ) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 18, height: 18)
                .background(Circle().fill(Color.accentColor))

            VStack(alignment: .leading, spacing: 2) {
                Text(settings.text(titleEN, zh: titleZH))
                    .font(.callout.weight(.medium))
                Text(settings.text(detailEN, zh: detailZH))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func bullet(_ english: String, _ chinese: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "circle.fill")
                .font(.system(size: 4))
                .foregroundStyle(.tertiary)
            Text(settings.text(english, zh: chinese))
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func definition(
        _ term: String,
        color: Color,
        en: String,
        zh: String
    ) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
                .padding(.top, 6)

            Text(term)
                .font(.system(.callout, design: .monospaced))
                .frame(width: 92, alignment: .leading)

            Text(settings.text(en, zh: zh))
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func legend(color: Color, en: String, zh: String) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(settings.text(en, zh: zh))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private func metricCard(
        name: String,
        tagEN: String,
        tagZH: String,
        detailEN: String,
        detailZH: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Text(name)
                    .font(.system(.callout, design: .monospaced).weight(.medium))
                Text(settings.text(tagEN, zh: tagZH))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.primary.opacity(0.07), in: Capsule())
            }
            Text(settings.text(detailEN, zh: detailZH))
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
    }

    private func pressureRow(
        _ level: MemoryPressureLevel,
        range: String,
        en: String,
        zh: String
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Circle()
                .fill(level.color)
                .frame(width: 8, height: 8)

            Text(level.title(settings))
                .font(.callout.weight(.medium))
                .frame(width: 64, alignment: .leading)

            Text(range)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.tertiary)
                .frame(width: 62, alignment: .leading)

            Text(settings.text(en, zh: zh))
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func signalRow(en: String, zh: String, actionEN: String, actionZH: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "arrow.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .padding(.top, 3)

            VStack(alignment: .leading, spacing: 2) {
                Text(settings.text(en, zh: zh))
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                Text(settings.text(actionEN, zh: actionZH))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func callout(_ english: String, _ chinese: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "info.circle")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.top, 1)
            Text(settings.text(english, zh: chinese))
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
    }
}
