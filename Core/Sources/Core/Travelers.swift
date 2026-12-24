import Foundation

/// Who goes out. Nobody chooses: each trip gets Penny, Walt or Dot at random. The pick is seeded by
/// the trip, so every screen that asks, now or later, gets the same answer without anything saved, and
/// it doesn't change if the trip ends early or another trip earns the day first.
public enum Travelers {
    /// One of `candidates`, the same every time for this key and seed. Any of the three if none are given.
    public static func pick(from candidates: Set<Traveler>, key: String, seed: UInt64) -> Traveler {
        let pool = Traveler.allCases.filter { candidates.isEmpty || candidates.contains($0) }
        return Seeded.element(of: pool, key: key, seed: seed) ?? .penny
    }

    /// Who goes out on a trip, running or ended. Any of the three, whether or not they've written a letter
    /// for the place the trip brings; the app has a short line for those they haven't.
    ///
    /// A run picked up again after an emergency exit gets the original run's traveler, who goes back out.
    public static func forTrip(_ occurrenceID: String, seed: UInt64) -> Traveler {
        pick(from: [], key: "trip:\(OccurrenceID.base(of: occurrenceID))", seed: seed)
    }
}
