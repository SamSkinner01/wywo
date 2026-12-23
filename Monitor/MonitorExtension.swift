import Core
import DeviceActivity
import Foundation

/// Starts and ends trips on schedule, even when the app isn't running.
/// Kept tiny: it reads one trip's settings, applies or lifts the block, and appends an event.
final class MonitorExtension: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        guard let tripID = TripKey.tripID(from: activity.rawValue) else { return }
        guard let files = SharedFiles.current() else { return }
        TripEngine(files: files, writer: .monitor).intervalStarted(tripID: tripID, now: Date(), calendar: .current)
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        guard let tripID = TripKey.tripID(from: activity.rawValue) else { return }
        guard let files = SharedFiles.current() else {
            // Without settings we can still lift the block, which is the safe direction.
            Shielding.clear(tripID: tripID)
            return
        }
        let engine = TripEngine(files: files, writer: .monitor)
        engine.intervalEnded(tripID: tripID, now: Date(), timeZone: .current)
        // A trip started by hand runs once. Free its activity slot; the app removes its settings.
        if engine.configs.trip(tripID)?.isManual ?? true {
            DeviceActivityCenter().stopMonitoring([activity])
        }
    }
}
