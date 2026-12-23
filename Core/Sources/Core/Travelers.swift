import Foundation

/// Who goes out. Nobody chooses: each trip gets Penny, Walt or Dot at random. The pick is seeded by
/// the trip, so every screen that asks, now or later, gets the same answer without anything saved.
public enum Travelers {
    /// One of `candidates`, the same every time for this key and seed. Any of the three if none are given.
    public static func pick(from candidates: Set<Traveler>, key: String, seed: UInt64) -> Traveler {
        let pool = Traveler.allCases.filter { candidates.isEmpty || candidates.contains($0) }
        return Seeded.element(of: pool, key: key, seed: seed) ?? .penny
    }

    /// Who can bring a visit back. For a place, only those who wrote it a letter, so a letter is never
    /// missing. Anyone for a return visit or an everyday stamp, whose lines every traveler has.
    public static func writers(of visit: PlaceVisit, place: Place?) -> Set<Traveler> {
        let everyone = Set(Traveler.allCases)
        guard visit.kind == .place, let place else { return everyone }
        let writers = Set(Traveler.allCases.filter { place.letter(from: $0) != nil })
        return writers.isEmpty ? everyone : writers
    }

    /// Who goes out on a trip, running or ended.
    ///
    /// A trip that starts after the day it's heading for was already earned can't bring a place back,
    /// so anyone can go. Any other trip might, so only someone who wrote that day's place a letter goes.
    /// Only the start decides, so the traveler doesn't change if the trip ends early or another trip
    /// earns the day first.
    ///
    /// - Parameters:
    ///   - earner: the trip that earned the day this one is heading for (see `Days.day(headingFor:calendar:)`), if any.
    ///   - writers: who can bring back that day's visit, given or still to come (see `writers(of:place:)`).
    public static func forTrip(_ record: TripRecord, earner: EarnedDay?, writers: Set<Traveler>, seed: UInt64) -> Traveler {
        let startedAfterDayWasEarned = earner.map { $0.occurrenceID != record.occurrenceID && $0.finishedAt <= record.start } ?? false
        return pick(from: startedAfterDayWasEarned ? Set(Traveler.allCases) : writers, key: "trip:\(record.occurrenceID)", seed: seed)
    }

    /// Who brings back a day's visit: the traveler of the trip that earned it, if they wrote the place a letter.
    /// That's nearly always. The exception is a trip whose day moved, say after crossing time zones; then
    /// someone who did write goes instead.
    public static func forVisit(_ visit: PlaceVisit, tripTraveler: Traveler, writers: Set<Traveler>, seed: UInt64) -> Traveler {
        writers.isEmpty || writers.contains(tripTraveler) ? tripTraveler : pick(from: writers, key: "visit:\(visit.day)", seed: seed)
    }
}
