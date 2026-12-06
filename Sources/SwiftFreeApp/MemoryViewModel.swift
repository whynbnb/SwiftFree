import Foundation
import Combine
import SwiftFreeCore

/// View model that periodically collects memory statistics.
@MainActor
class MemoryViewModel: ObservableObject {
    @Published var info: MemoryInfo?
    @Published var interval: TimeInterval = 2.0

    private var timer: Timer?

    func startMonitoring() {
        refresh()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }
    }

    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
    }

    func refresh() {
        info = MemoryInfo.collect()
    }

    func updateInterval(_ newInterval: TimeInterval) {
        interval = newInterval
        if timer != nil {
            startMonitoring()
        }
    }
}
