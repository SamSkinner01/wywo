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

    func earner(_ record: TripRecord) -> EarnedDay? {
        Days.earned([record], calendar: ny).first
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

    @Test func onlyThoseWhoWroteAPlaceGoThere() throws {
        let json = """
        {"version": 1, "places": [
          {"id": "ronda", "name": "Ronda", "country": "Spain", "status": "ready", "drawing": "bridge", "fact": "A fact.",
           "factSource": null, "photo": null, "letters": {"penny": "Hi.", "walt": null, "dot": " "}},
          {"id": "bled", "name": "Bled", "country": "Slovenia", "status": "ready", "drawing": "boat", "fact": "A fact.",
           "factSource": null, "photo": null, "letters": {"penny": null, "walt": null, "dot": null}}
        ]}
        """
        let catalog = try PlaceCatalog(json: Data(json.utf8))
        let day = DayKey(year: 2026, month: 12, day: 23)
        #expect(Travelers.writers(of: PlaceVisit(day: day, placeID: "ronda", kind: .place, number: 1), place: catalog.place("ronda")) == [.penny])
        // Nobody wrote it: anyone, rather than nobody.
        #expect(Travelers.writers(of: PlaceVisit(day: day, placeID: "bled", kind: .place, number: 1), place: catalog.place("bled")) == everyone)
        #expect(Travelers.writers(of: PlaceVisit(day: day, placeID: "cafe", kind: .everyday, number: 40), place: nil) == everyone)
        #expect(Travelers.writers(of: PlaceVisit(day: day, placeID: "ronda", kind: .returnVisit, number: 100), place: catalog.place("ronda")) == everyone)
    }

    @Test func aTripThatMightBringAPlaceSendsSomeoneWhoWroteIt() {
        for index in 0..<30 {
            let trip = record(moment(2026, 12, 23, 9, in: ny), plannedEnd: moment(2026, 12, 23, 11, in: ny), id: "t\(index)")
            #expect(Travelers.forTrip(trip, earner: nil, writers: [.dot], seed: seed) == .dot)
        }
    }

    @Test func aTripAfterTheDayWasEarnedCanSendAnyone() {
        let first = record(moment(2026, 12, 23, 9, in: ny), plannedEnd: moment(2026, 12, 23, 10, in: ny), endedAt: moment(2026, 12, 23, 10, in: ny))
        let picks = (0..<60).map { index in
            let later = record(moment(2026, 12, 23, 14, in: ny), plannedEnd: moment(2026, 12, 23, 15, in: ny), id: "later\(index)")
            return Travelers.forTrip(later, earner: earner(first), writers: [.penny], seed: seed)
        }
        #expect(Set(picks) == everyone)
    }

    @Test func endingEarlyOrFinishingKeepsWhoWentOut() {
        let start = moment(2026, 12, 23, 9, in: ny)
        let end = moment(2026, 12, 23, 11, in: ny)
        for index in 0..<30 {
            let id = "trip\(index)"
            let running = Travelers.forTrip(record(start, plannedEnd: end, id: id), earner: nil, writers: everyone, seed: seed)
            let early = record(start, plannedEnd: end, endedAt: moment(2026, 12, 23, 10, in: ny), early: true, id: id)
            #expect(Travelers.forTrip(early, earner: nil, writers: everyone, seed: seed) == running)
            let finished = record(start, plannedEnd: end, endedAt: end, id: id)
            #expect(Travelers.forTrip(finished, earner: earner(finished), writers: everyone, seed: seed) == running)
        }
    }

    @Test func anotherTripEarningTheDayFirstDoesNotChangeWhoIsOut() {
        // B starts first and is heading for a place only Walt wrote. A, started later, finishes first.
        let b = record(moment(2026, 12, 23, 9, in: ny), plannedEnd: moment(2026, 12, 23, 17, in: ny), id: "b")
        let a = record(moment(2026, 12, 23, 10, in: ny), plannedEnd: moment(2026, 12, 23, 11, in: ny), endedAt: moment(2026, 12, 23, 11, in: ny))
        #expect(Travelers.forTrip(b, earner: nil, writers: [.walt], seed: seed) == .walt)
        #expect(Travelers.forTrip(b, earner: earner(a), writers: [.walt], seed: seed) == .walt)
    }

    @Test func aNightTripIsHeadingForTheDayItEnds() {
        let night = record(moment(2026, 12, 23, 22, in: ny), plannedEnd: moment(2026, 12, 24, 7, in: ny))
        #expect(Days.day(headingFor: night, calendar: ny) == DayKey(year: 2026, month: 12, day: 24))
        // Ended early before midnight, it was still heading for the next day.
        let early = record(moment(2026, 12, 23, 22, in: ny), plannedEnd: moment(2026, 12, 24, 7, in: ny), endedAt: moment(2026, 12, 23, 23, in: ny), early: true)
        #expect(Days.day(headingFor: early, calendar: ny) == DayKey(year: 2026, month: 12, day: 24))
    }

    @Test func aVisitKeepsItsTripsTravelerWhenTheyWroteIt() {
        let visit = PlaceVisit(day: DayKey(year: 2026, month: 12, day: 23), placeID: "ronda", kind: .place, number: 1)
        #expect(Travelers.forVisit(visit, tripTraveler: .walt, writers: [.penny, .walt], seed: seed) == .walt)
        #expect(Travelers.forVisit(visit, tripTraveler: .dot, writers: [.penny], seed: seed) == .penny)
    }

    @Test func oneGoalIsPickedTheSameWayEveryTime() {
        let goals = ["learn guitar", "sleep better", "be there at dinner"]
        #expect(Seeded.element(of: goals, key: "a", seed: seed) == Seeded.element(of: goals, key: "a", seed: seed))
        #expect(Set((0..<40).compactMap { Seeded.element(of: goals, key: "day\($0)", seed: seed) }) == Set(goals))
        #expect(Seeded.element(of: [String](), key: "a", seed: seed) == nil)
    }
}
