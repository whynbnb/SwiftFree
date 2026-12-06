import Foundation
import Combine
import SwiftFreeCore

/// View model that periodically collects memory statistics.
///
/// The model is owned by the app delegate so the menu bar item and the main
/// window observe the same snapshot. Locking pauses the timer while keeping the
/// current snapshot visible; a manual refresh still updates it.
@MainActor
final class MemoryViewModel: ObservableObject {
    @Published var info: MemoryInfo?
    @Published private(set) var interval: TimeInterval = 2.0
    @Published private(set) var isLocked = false
    @Published private(set) var lastUpdated: Date?

    /// Top-memory processes, collected only while the Processes page is visible.
    @Published private(set) var processes: [ProcessUsage] = []
    @Published private(set) var processGroup: ProcessGrouping = .auto
    @Published private(set) var processUseRSS = false
    @Published private(set) var processPrecise = false
    @Published private(set) var processLimit = 15
    @Published private(set) var processesUpdated: Date?
    @Published private(set) var isCollectingProcesses = false

    private var timer: Timer?
    private var isMonitoring = false
    private var processCollectionEnabled = false
    private var processCollectionTask: Task<Void, Never>?
    private var processGeneration = 0

    func startMonitoring() {
        isMonitoring = true
        refresh()
        restartTimer()
    }

    func stopMonitoring() {
        isMonitoring = false
        timer?.invalidate()
        timer = nil
    }

    func refresh() {
        info = MemoryInfo.collect()
        lastUpdated = Date()
        if processCollectionEnabled {
            refreshProcesses()
        }
    }

    // MARK: - Process list

    /// Starts or stops collecting the top-memory process list. The app only
    /// pays for `ps` + `proc_pid_rusage` while the Processes page is visible.
    func setProcessCollection(_ enabled: Bool) {
        guard enabled != processCollectionEnabled else { return }
        processCollectionEnabled = enabled

        if enabled {
            refreshProcesses(force: true)
        } else {
            processCollectionTask?.cancel()
            processCollectionTask = nil
            isCollectingProcesses = false
            processGeneration += 1
        }
    }

    func updateProcessGroup(_ group: ProcessGrouping) {
        guard group != processGroup else { return }
        processGroup = group
        if processCollectionEnabled {
            refreshProcesses(force: true)
        }
    }

    func updateProcessUseRSS(_ useRSS: Bool) {
        guard useRSS != processUseRSS else { return }
        processUseRSS = useRSS
        if processCollectionEnabled {
            refreshProcesses(force: true)
        }
    }

    func updateProcessPrecise(_ precise: Bool) {
        guard precise != processPrecise else { return }
        processPrecise = precise
        if processCollectionEnabled {
            refreshProcesses(force: true)
        }
    }

    func updateProcessLimit(_ limit: Int) {
        let clamped = min(max(limit, 1), 200)
        guard clamped != processLimit else { return }
        processLimit = clamped
        if processCollectionEnabled {
            refreshProcesses(force: true)
        }
    }

    private func refreshProcesses(force: Bool = false) {
        guard processCollectionEnabled else { return }
        if isCollectingProcesses && !force { return }

        processCollectionTask?.cancel()
        processGeneration += 1
        let generation = processGeneration
        let grouping = processGroup
        let useRSS = processUseRSS
        let precise = processPrecise
        let top = processLimit
        isCollectingProcesses = true

        processCollectionTask = Task.detached(priority: .utility) { [weak self] in
            let snapshot = ProcessCollector.collect(
                top: top,
                grouping: grouping,
                useRSS: useRSS,
                precise: precise
            )
            guard !Task.isCancelled else { return }
            await MainActor.run { [weak self] in
                self?.applyProcesses(snapshot, generation: generation)
            }
        }
    }

    private func applyProcesses(_ snapshot: ProcessSnapshot, generation: Int) {
        guard generation == processGeneration else { return }
        processes = snapshot.processes
        processesUpdated = snapshot.updated
        isCollectingProcesses = false
    }

    func updateInterval(_ newInterval: TimeInterval) {
        interval = newInterval
        if isMonitoring && !isLocked {
            restartTimer()
        }
    }

    func setLocked(_ locked: Bool) {
        guard locked != isLocked else { return }
        isLocked = locked
        timer?.invalidate()
        timer = nil
        if !locked && isMonitoring {
            refresh()
            restartTimer()
        }
    }

    func toggleLock() {
        setLocked(!isLocked)
    }

    private func restartTimer() {
        timer?.invalidate()
        timer = nil
        guard isMonitoring, !isLocked else { return }

        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }
    }
}
