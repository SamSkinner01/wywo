import Core
import DeviceActivity
import Foundation

/// Starts and ends trips on schedule, even when the app isn't running.
/// Kept tiny: it reads one trip's settings, applies or lifts the block, and appends an event.
final class MonitorExtension: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        guard let (tripID, _) = TripKey.parse(activityName: activity.rawValue),
              let files = SharedFiles.current() else { return }
        engine(files).intervalStarted(tripID: tripID, now: Date(), calendar: .current)
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        guard let (tripID, kind) = TripKey.parse(activityName: activity.rawValue) else { return }
        if let files = SharedFiles.current() {
            engine(files).intervalEnded(tripID: tripID, kind: kind, now: Date(), timeZone: .current)
        } else {
            // Without shared files we can still lift the block, which is the safe direction.
            Shielding.clear(tripID: tripID, kind: kind)
        }
        // A trip started by hand runs once. Free its activity slot; the app removes its settings.
        if kind == .manual {
            DeviceActivityCenter().stopMonitoring([activity])
        }
    }

    private func engine(_ files: SharedFiles) -> TripEngine {
        var engine = TripEngine(files: files, writer: .monitor)
        engine.finished = { day in
            MorningNotices.schedule(
                for: day,
                files: files,
                now: Date(),
                calendar: .current,
                title: MorningNoticeText.title,
                body: MorningNoticeText.body
            )
        }
        return engine
    }
}

/// The monitor's words for the morning notice. They name nobody: the traveler who stamps a day is the one
/// from the trip that earned it, and the monitor can't tell which trip that was without reading the whole
/// log. If the app opens again that day, it replaces this notice with one from the right traveler, with
/// the streak in it.
enum MorningNoticeText {
    // DRAFT: not in the designs, which only have Penny's version.
    static var title: String { String(localized: "Yesterday's stamp is in") }
    static var body: String { String(localized: "You didn't get to it, so it was done for you at 12:01. It's a bit crooked.") }
}
