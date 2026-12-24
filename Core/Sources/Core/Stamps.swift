import Foundation

/// What happened to an earned day's stamp.
public struct StampRecord: Hashable, Sendable, Codable {
    /// Who stamped the day, or that nobody did.
    public enum By: String, Hashable, Sendable, Codable {
        /// Pressed by the user.
        case user
        /// The traveler stamped it at 12:01 AM, because the user didn't.
        case traveler
        /// "Stamp for me" was off: the day stays earned but blank.
        case blank
    }

    /// The earned day.
    public let day: DayKey
    /// Who stamped it, if anyone.
    public let by: By
    /// When the record was made.
    ///
    /// For a record from ``Stamping/catchUp(earned:stamps:today:stampForMe:now:)``, that's when the
    /// app caught up, not 12:01 AM.
    public let at: Date

    /// A record with these parts.
    public init(day: DayKey, by: By, at: Date) {
        self.day = day
        self.by = by
        self.at = at
    }
}

/// Who stamps an earned day, and when.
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
    ///
    /// - Parameters:
    ///   - earned: the earned days.
    ///   - stamps: the records so far, from ``Stamping/resolve(_:)``.
    ///   - today: the current local day. Earlier days are over.
    ///   - stampForMe: the "Stamp for me" setting. On, the traveler stamps; off, the days stay blank.
    ///   - now: the time put on the new records.
    /// - Returns: the new records, oldest first.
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
    /// The ink color.
    public enum Ink: Int, Hashable, Sendable, CaseIterable {
        /// Blue ink.
        case blue
        /// Red ink.
        case red
        /// Yellow ink.
        case yellow
    }

    /// How many frame shapes there are.
    public static let frameCount = 6
    /// How many detail lines there are.
    public static let detailCount = 5
    /// The most a stamp turns either way, in degrees.
    public static let maximumTurn = 8

    /// Index into the frame shapes: round, box, hexagon, oval, arch, ticket.
    public let frame: Int
    /// The ink color.
    public let ink: Ink
    /// Filled with the ink, with the drawing knocked out. Yellow stamps are always filled.
    public let solid: Bool
    /// Index into the detail lines: none, a rule, a dotted rule, a dotted ring, dashes.
    public let detail: Int
    /// How far the stamp is turned, in degrees, -8...8.
    public let turn: Int

    /// A design with these parts.
    public init(frame: Int, ink: Ink, solid: Bool, detail: Int, turn: Int) {
        self.frame = frame
        self.ink = ink
        self.solid = solid
        self.detail = detail
        self.turn = turn
    }

    /// The design for a place's stamp, the same every time for this place and user.
    ///
    /// - Parameters:
    ///   - placeID: the place's ID, or another key for a variant of its stamp.
    ///   - userSeed: the user's seed, so another user's stamp for the same place can look different.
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
