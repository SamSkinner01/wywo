import Foundation
import Testing
@testable import Core

@Suite("Picking a trip up after it ended early")
struct ResumingTests {
    let ny = calendar("America/New_York")
    let trip = UUID()
    let everyDay = RegularSchedule(days: days(1, 2, 3, 4, 5, 6, 7), start: clock(9), end: clock(17))

    func at(_ hour: Int, _ minute: Int = 0, day: Int = 21) -> Date {
        moment(2026, 12, day, hour, minute, in: ny)
    }

    func run(day: Int = 21) -> String {
        OccurrenceID.regular(tripID: trip, startDay: DayKey(year: 2026, month: 12, day: day))
    }

    /// Started at 9:00 for 17:00, then ended early at 10:00.
    func exited(_ method: EndMethod = .emergency, day: Int = 21) -> [TripEvent] {
        [
            .make(.started, trip: trip, occurrence: run(day: day), at: at(9, day: day), plannedEnd: at(17, day: day)),
            .make(.endedEarly, trip: trip, occurrence: run(day: day), at: at(10, day: day), method: method),
        ]
    }

    func resumable(_ events: [TripEvent], now: Date, schedule: RegularSchedule? = nil) -> Resuming.Resume? {
        Resuming.resumable(TripLog.records(from: events), tripID: trip, schedule: schedule ?? everyDay, now: now, calendar: ny)
    }

    @Test(arguments: [EndMethod.justTap, .waited, .nfcTag, .qrCode, .emergency])
    func anyWayBackInCanBePickedUpUntilTheScheduledEnd(method: EndMethod) {
        let resume = resumable(exited(method), now: at(11))
        #expect(resume == Resuming.Resume(tripID: trip, resumes: run(), occurrenceID: run() + "+1", end: at(17)))
    }

    @Test func notWithLessThanTheShortestTripLeft() {
        #expect(resumable(exited(), now: at(16, 40)) != nil)
        #expect(resumable(exited(), now: at(16, 41)) == nil)
        #expect(resumable(exited(), now: at(17, 30)) == nil)
    }

    @Test func notOnTheNextDay() {
        #expect(resumable(exited(), now: at(11, day: 22)) == nil)
    }

    @Test func notWhileRunningOrAfterFinishing() {
        let started = [TripEvent.make(.started, trip: trip, occurrence: run(), at: at(9), plannedEnd: at(17))]
        #expect(resumable(started, now: at(11)) == nil)
        let finished = started + [.make(.finished, trip: trip, occurrence: run(), at: at(17))]
        #expect(resumable(finished, now: at(11, day: 22)) == nil)
    }

    @Test func notAnotherTripsExit() {
        let other = Resuming.resumable(TripLog.records(from: exited()), tripID: UUID(), schedule: everyDay, now: at(11), calendar: ny)
        #expect(other == nil)
    }

    @Test func notIfTheScheduleNoLongerRunsNow() {
        let afternoons = RegularSchedule(days: days(1, 2, 3, 4, 5, 6, 7), start: clock(13), end: clock(17))
        #expect(resumable(exited(), now: at(11), schedule: afternoons) == nil)
    }

    @Test func aPickedUpRunExitedAgainCanBePickedUpAgain() {
        let events = exited() + [
            .make(.started, trip: trip, occurrence: run() + "+1", at: at(11), plannedEnd: at(17)),
            .make(.endedEarly, trip: trip, occurrence: run() + "+1", at: at(12), method: .emergency),
        ]
        let resume = resumable(events, now: at(13))
        #expect(resume?.resumes == run() + "+1")
        #expect(resume?.occurrenceID == run() + "+2")
        #expect(resume?.end == at(17))
    }

    @Test func aTripThatCrossesMidnightCanBePickedUpAfterMidnight() {
        let nights = RegularSchedule(days: days(1, 2, 3, 4, 5, 6, 7), start: clock(22), end: clock(6))
        let events: [TripEvent] = [
            .make(.started, trip: trip, occurrence: run(), at: at(22), plannedEnd: at(6, day: 22)),
            .make(.endedEarly, trip: trip, occurrence: run(), at: at(23), method: .emergency),
        ]
        let resume = resumable(events, now: at(1, day: 22), schedule: nights)
        #expect(resume?.occurrenceID == run() + "+1")
        #expect(resume?.end == at(6, day: 22))
    }

    @Test func aPickedUpRunThatFinishesEarnsTheDayAndBothPartsCount() {
        let events = exited() + [
            .make(.started, trip: trip, occurrence: run() + "+1", at: at(11), plannedEnd: at(17)),
            .make(.finished, trip: trip, occurrence: run() + "+1", at: at(17)),
        ]
        let records = TripLog.records(from: events)
        let earned = Days.earned(records, calendar: ny)
        #expect(earned.map(\.day) == [DayKey(year: 2026, month: 12, day: 21)])
        #expect(earned.first?.occurrenceID == run() + "+1")
        #expect(TripLog.timeBack(records) == 7 * 3600)
        // Picking up doesn't give the exit back.
        #expect(EmergencyExits.remaining(records, now: at(18), calendar: ny) == EmergencyExits.perMonth - 1)
    }

    @Test func pickedUpAfterATagAndFinishedEarnsTheDayAndUsesNoExit() {
        let events = exited(.nfcTag) + [
            .make(.started, trip: trip, occurrence: run() + "+1", at: at(11), plannedEnd: at(17)),
            .make(.finished, trip: trip, occurrence: run() + "+1", at: at(17)),
        ]
        let records = TripLog.records(from: events)
        #expect(Days.earned(records, calendar: ny).map(\.day) == [DayKey(year: 2026, month: 12, day: 21)])
        #expect(EmergencyExits.remaining(records, now: at(18), calendar: ny) == EmergencyExits.perMonth)
    }

    @Test func aTagThenAnEmergencyExitThenATapCanEachBePickedUp() {
        var events = exited(.nfcTag)
        for (number, method) in [(1, EndMethod.emergency), (2, .justTap)] {
            let id = run() + "+\(number)"
            #expect(resumable(events, now: at(10 + number))?.occurrenceID == id)
            events += [
                .make(.started, trip: trip, occurrence: id, at: at(10 + number), plannedEnd: at(17)),
                .make(.endedEarly, trip: trip, occurrence: id, at: at(10 + number, 30), method: method),
            ]
        }
        #expect(resumable(events, now: at(13))?.occurrenceID == run() + "+3")
    }

    @Test func runIDs() {
        let original = run()
        #expect(OccurrenceID.base(of: original) == original)
        #expect(OccurrenceID.resumeNumber(of: original) == 0)
        let second = OccurrenceID.resumed(OccurrenceID.resumed(original, number: 1), number: 2)
        #expect(second == original + "+2")
        #expect(OccurrenceID.base(of: second) == original)
        #expect(OccurrenceID.resumeNumber(of: second) == 2)
        #expect(OccurrenceID.base(of: OccurrenceID.manual(tripID: trip)) == trip.uuidString)
        // Only a positive number after the last "+" marks a resumed run.
        #expect(OccurrenceID.base(of: "a+0") == "a+0")
        #expect(OccurrenceID.base(of: "a+b") == "a+b")
        #expect(second.count <= OccurrenceID.maximumLength)
    }

    @Test func theSameTravelerGoesBackOut() {
        for seed: UInt64 in [1, 42, 9_999] {
            #expect(Travelers.forTrip(run() + "+1", seed: seed) == Travelers.forTrip(run(), seed: seed))
        }
    }
}
