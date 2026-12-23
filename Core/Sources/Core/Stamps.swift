import Foundation

/// What happened to an earned day's stamp.
public struct StampRecord: Hashable, Sendable, Codable {
    public enum By: String, Hashable, Sendable, Codable {
        /// Pressed by the user.
        case user
        /// The traveler stamped it at 12:01 AM, because the user didn't.
        case traveler
        /// "Stamp for me" was off: the day stays earned but blank.
        case blank
    }

    public let day: DayKey
    public let by: By
    public let at: Date

    public init(day: DayKey, by: By, at: Date) {
        self.day = day
        self.by = by
        self.at = at
    }
}

public enum Stamping {
    /// One record per day. A user stamp wins; otherwise the earliest record does.
    public static func resolve(_ records: [StampRecord]) -> [DayKey: StampRecord] {
        var result: [DayKey: StampRecord] = [:]
        for record in records where record.day.isValid {
            guard let current = result[record.day] else {
                result[record.day] = record
                continue
            }
            if current.by == .user { continue }
            if record.by == .user || record.at < current.at { result[record.day] = record }
        }
        return result
    }

    /// The user can press the stamp for an earned day until it's over: no record yet, and not before today.
    public static func canStamp(_ day: DayKey, earned: Set<DayKey>, stamps: [DayKey: StampRecord], today: DayKey) -> Bool {
        earned.contains(day) && stamps[day] == nil && day >= today
    }

    /// Records for earned days before `today` that nobody stamped. No background work is needed:
    /// this runs whenever the app opens, however long it's been.
    public static func catchUp(
        earned: [DayKey],
        stamps: [DayKey: StampRecord],
        today: DayKey,
        stampForMe: Bool,
        now: Date
    ) -> [StampRecord] {
        earned.filter { $0 < today && stamps[$0] == nil }
            .sorted()
            .map { StampRecord(day: $0, by: stampForMe ? .traveler : .blank, at: now) }
    }
}

/// A stamp's look, drawn from parts and seeded by place and user, so a stamp always looks the same.
/// See `design/Maker.dc.html` in the handoff.
public struct StampDesign: Hashable, Sendable {
    public enum Ink: Int, Hashable, Sendable, CaseIterable {
        case blue
        case red
        case yellow
    }

    public static let frameCount = 6
    public static let detailCount = 5
    public static let maximumTurn = 8

    /// Index into the frame shapes: round, box, hexagon, oval, arch, ticket.
    public let frame: Int
    public let ink: Ink
    /// Filled with the ink, with the drawing knocked out. Yellow stamps are always filled.
    public let solid: Bool
    /// Index into the detail lines: none, a rule, a dotted rule, a dotted ring, dashes.
    public let detail: Int
    /// Degrees, -8...8.
    public let turn: Int

    public init(frame: Int, ink: Ink, solid: Bool, detail: Int, turn: Int) {
        self.frame = frame
        self.ink = ink
        self.solid = solid
        self.detail = detail
        self.turn = turn
    }

    public static func make(placeID: String, userSeed: UInt64) -> StampDesign {
        var random = SplitMix64(seed: Seeded.hash("\(placeID)#\(userSeed)"))
        let frame = random.next(below: frameCount)
        let ink = Ink.allCases[random.next(below: Ink.allCases.count)]
        let solid = ink == .yellow || random.unit() < 0.4
        let detail = random.next(below: detailCount)
        let turn = random.next(below: maximumTurn * 2 + 1) - maximumTurn
        return StampDesign(frame: frame, ink: ink, solid: solid, detail: detail, turn: turn)
    }
}
