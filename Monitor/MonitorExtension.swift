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
            let traveler = files.profile.load().traveler
            MorningNotices.schedule(
                for: day,
                files: files,
                now: Date(),
                calendar: .current,
                title: MorningNoticeText.title(traveler),
                body: MorningNoticeText.body(traveler)
            )
        }
        return engine
    }
}

/// The monitor's words for the morning notice. The app has its own copy, which adds the streak.
enum MorningNoticeText {
    static func title(_ traveler: Traveler) -> String {
        switch traveler {
        case .penny: String(localized: "Penny stamped yesterday")
        case .walt: String(localized: "Walt stamped yesterday")
        case .dot: String(localized: "Dot stamped yesterday")
        }
    }

    static func body(_ traveler: Traveler) -> String {
        switch traveler {
        case .penny: String(localized: "You fell asleep, so I did it. It's a bit crooked.")
        // DRAFT: Walt's and Dot's lines aren't in the designs.
        case .walt: String(localized: "You weren't around, so I did it. Bit crooked. Went to the bakery after.")
        case .dot: String(localized: "I did it for you, slowly. It's a bit crooked.")
        }
    }
}
