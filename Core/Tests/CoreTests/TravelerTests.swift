import Foundation
import Testing
@testable import Core

@Suite("Who goes out")
struct TravelerTests {
    let ny = calendar("America/New_York")
    let everyone = Set(Traveler.allCases)
    let seed: UInt64 = 42

    /// A trip from its log: running, finished, or ended early at `endedAt` before its planned end.
    func record(_ start: Date, plannedEnd: Date, endedAt: Date? = nil, early: Bool = false, id: String = UUID().uuidString) -> TripRecord {
        let trip = UUID()
        var events = [TripEvent.make(.started, trip: trip, occurrence: id, at: start, plannedEnd: plannedEnd)]
        if let endedAt {
            events.append(.make(early ? .endedEarly : .finished, trip: trip, occurrence: id, at: endedAt))
        }
        return TripLog.records(from: events)[0]
    }

    @Test func aPickIsStableAndUsesOnlyTheCandidates() {
        #expect(Travelers.pick(from: everyone, key: "trip:a", seed: seed) == Travelers.pick(from: everyone, key: "trip:a", seed: seed))
        let picks = (0..<60).map { Travelers.pick(from: everyone, key: "trip:\($0)", seed: seed) }
        #expect(Set(picks) == everyone)
        let onlyWalt = (0..<20).map { Travelers.pick(from: [.walt], key: "trip:\($0)", seed: seed) }
        #expect(Set(onlyWalt) == [.walt])
        let none = (0..<60).map { Travelers.pick(from: [], key: "trip:\($0)", seed: seed) }
        #expect(Set(none) == everyone)
    }

    @Test func anyoneCanGoOnAnyTripAndItStaysTheSame() {
        let picks = (0..<60).map { Travelers.forTrip("trip\($0)", seed: seed) }
        #expect(Set(picks) == everyone)
        #expect(Travelers.forTrip("trip7", seed: seed) == Travelers.forTrip("trip7", seed: seed))
        // Another user, another set of picks.
        #expect((0..<60).map { Travelers.forTrip("trip\($0)", seed: 43) } != picks)
    }

    @Test func aNightTripIsHeadingForTheDayItEnds() {
        let night = record(moment(2026, 12, 23, 22, in: ny), plannedEnd: moment(2026, 12, 24, 7, in: ny))
        #expect(Days.day(headingFor: night, calendar: ny) == DayKey(year: 2026, month: 12, day: 24))
        // Ended early before midnight, it was still heading for the next day.
        let early = record(moment(2026, 12, 23, 22, in: ny), plannedEnd: moment(2026, 12, 24, 7, in: ny), endedAt: moment(2026, 12, 23, 23, in: ny), early: true)
        #expect(Days.day(headingFor: early, calendar: ny) == DayKey(year: 2026, month: 12, day: 24))
    }

    @Test func oneGoalIsPickedTheSameWayEveryTime() {
        let goals = ["learn guitar", "sleep better", "be there at dinner"]
        #expect(Seeded.element(of: goals, key: "a", seed: seed) == Seeded.element(of: goals, key: "a", seed: seed))
        #expect(Set((0..<40).compactMap { Seeded.element(of: goals, key: "day\($0)", seed: seed) }) == Set(goals))
        #expect(Seeded.element(of: [String](), key: "a", seed: seed) == nil)
    }
}
