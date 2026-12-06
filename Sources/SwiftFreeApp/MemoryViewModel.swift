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

    private var timer: Timer?
    private var isMonitoring = false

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
