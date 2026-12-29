import Foundation
import Testing
@testable import Core

/// A finished trip that hasn't been stamped, or whose return hasn't been seen, must never hold up the next one.
@Suite("An unstamped trip never holds up the next")
struct NextTripTests {
    let ny = calendar("America/New_York")
    let morning = UUID()
    let afternoon = UUID()

    func at(_ hour: Int, _ minute: Int = 0, day: Int = 21) -> Date {
        moment(2026, 12, day, hour, minute, in: ny)
    }

    func dayKey(_ day: Int) -> DayKey { DayKey(year: 2026, month: 12, day: day) }

    func run(_ trip: UUID, day: Int = 21) -> String {
        OccurrenceID.regular(tripID: trip, startDay: dayKey(day))
    }

    /// The monitor's events for a scheduled run, from its start to its end on time.
    func finished(_ trip: UUID, from start: Int, to end: Int, day: Int = 21) -> [TripEvent] {
        [
            .make(.started, trip: trip, occurrence: run(trip, day: day), at: at(start, day: day), plannedEnd: at(end, day: day), writer: .monitor),
            .make(.finished, trip: trip, occurrence: run(trip, day: day), at: at(end, day: day), writer: .monitor),
        ]
    }

    func started(_ trip: UUID, from start: Int, to end: Int, day: Int = 21) -> [TripEvent] {
        [.make(.started, trip: trip, occurrence: run(trip, day: day), at: at(start, day: day), plannedEnd: at(end, day: day), writer: .monitor)]
    }

    func pick(_ events: [TripEvent], seen: Set<String> = []) -> Returns.Pick {
        let records = TripLog.records(from: events)
        return Returns.pick(records, seen: seen, earned: Days.earned(records, calendar: ny), calendar: ny)
    }

    // MARK: Starting

    @Test func tomorrowsRunStartsWithTodayUnstamped() {
        // The morning trip finished at noon. Nobody opened the app, so there's no stamp and the return is unseen.
        let closed = TripRunState(occurrenceID: run(morning), phase: .closed, startedAt: at(9), plannedEnd: at(12))
        #expect(TripRunMachine.onStart(current: closed, occurrenceID: run(morning, day: 22)) == .begin(finishingPrevious: nil))
    }

    @Test func anotherTripStartsTheSameDayWithTheFirstUnstamped() {
        #expect(TripRunMachine.onStart(current: nil, occurrenceID: run(afternoon)) == .begin(finishingPrevious: nil))
        let records = TripLog.records(from: finished(morning, from: 9, to: 12) + started(afternoon, from: 13, to: 17))
        #expect(records.first { $0.tripID == afternoon }?.outcome == .inProgress)
    }

    @Test func tomorrowsRunStartsEvenIfTodaysEndWasMissed() {
        // The monitor never logged the end. The next start finishes it on time and begins the new run.
        let open = TripRunState(occurrenceID: run(morning), phase: .open, startedAt: at(9), plannedEnd: at(12))
        #expect(TripRunMachine.onStart(current: open, occurrenceID: run(morning, day: 22)) == .begin(finishingPrevious: open))
    }

    // MARK: What the app shows

    @Test func aRunningTripComesBeforeAnEarlierTripsReturn() {
        #expect(CoverOrder.first(of: [.returnTrip, .out]) == .out)
        #expect(CoverOrder.first(of: [.travelerStamp, .out]) == .out)
        #expect(CoverOrder.first(of: [.travelerStamp, .returnTrip, .out]) == .out)
    }

    @Test func gettingBackInComesFirst() {
        #expect(CoverOrder.first(of: [.out, .returnTrip, .gettingBackIn]) == .gettingBackIn)
    }

    @Test func aReturnComesBeforeATravelersStamp() {
        #expect(CoverOrder.first(of: [.travelerStamp, .returnTrip]) == .returnTrip)
        #expect(CoverOrder.first(of: [.travelerStamp]) == .travelerStamp)
        #expect(CoverOrder.first(of: []) == nil)
    }

    // MARK: Which return

    @Test func aRunStillGoingHasNoReturn() {
        #expect(pick(started(morning, from: 9, to: 12)) == Returns.Pick(due: nil, passedOver: []))
    }

    @Test func theFirstTripsReturnWaitsWhileTheNextRuns() {
        let pick = pick(finished(morning, from: 9, to: 12) + started(afternoon, from: 13, to: 17))
        #expect(pick.due?.occurrenceID == run(morning))
        #expect(pick.passedOver.isEmpty)
    }

    @Test func afterALaterTripTheDaysLetterComesBack() {
        let pick = pick(finished(morning, from: 9, to: 12) + finished(afternoon, from: 13, to: 17))
        #expect(pick.due?.occurrenceID == run(morning))
        #expect(pick.passedOver == [run(afternoon)])
    }

    @Test func aLaterTripThatEndedEarlyStillLetsTheDaysLetterComeBack() {
        let events = finished(morning, from: 9, to: 12) + started(afternoon, from: 13, to: 17)
            + [.make(.endedEarly, trip: afternoon, occurrence: run(afternoon), at: at(14), method: .emergency)]
        #expect(pick(events).due?.occurrenceID == run(morning))
    }

    @Test func onceTheDaysLetterIsSeenTheLatestTripsReturnShows() {
        let pick = pick(finished(morning, from: 9, to: 12) + finished(afternoon, from: 13, to: 17), seen: [run(morning)])
        #expect(pick.due?.occurrenceID == run(afternoon))
        #expect(pick.passedOver.isEmpty)
    }

    @Test func aTripThatEarnedItsOwnDayIsShownAndYesterdaysIsPassedOver() {
        let pick = pick(finished(morning, from: 9, to: 12) + finished(afternoon, from: 13, to: 17, day: 22))
        #expect(pick.due?.occurrenceID == run(afternoon, day: 22))
        #expect(pick.passedOver == [run(morning)])
    }

    @Test func onlyTheDaysFirstTripComesBackOfSeveral() {
        let evening = UUID()
        let events = finished(morning, from: 9, to: 11) + finished(afternoon, from: 13, to: 15) + finished(evening, from: 18, to: 20)
        let pick = pick(events)
        #expect(pick.due?.occurrenceID == run(morning))
        #expect(Set(pick.passedOver) == [run(afternoon), run(evening)])
    }

    @Test func nothingUnseenNothingDue() {
        let events = finished(morning, from: 9, to: 12)
        #expect(pick(events, seen: [run(morning)]) == Returns.Pick(due: nil, passedOver: []))
    }

    // MARK: Stamping later

    @Test func aDayLeftUnstampedCanBeStampedUntilMidnightThenTheTravelerDoesIt() {
        let records = TripLog.records(from: finished(morning, from: 9, to: 12))
        let earned = Set(Days.earned(records, calendar: ny).map(\.day))
        #expect(Stamping.canStamp(dayKey(21), earned: earned, stamps: [:], today: dayKey(21)))
        #expect(!Stamping.canStamp(dayKey(21), earned: earned, stamps: [:], today: dayKey(22)))
        let late = Stamping.catchUp(earned: Array(earned), stamps: [:], today: dayKey(22), stampForMe: true, now: at(8, day: 22))
        #expect(late.map(\.day) == [dayKey(21)])
        #expect(late.map(\.by) == [.traveler])
    }

    @Test func aDayLeftUnstampedStillCountsForTheStreak() {
        let records = TripLog.records(from: finished(morning, from: 9, to: 12) + finished(morning, from: 9, to: 12, day: 22))
        let earned = Set(Days.earned(records, calendar: ny).map(\.day))
        let streak = Streak.current(earned: earned, today: dayKey(22), restDays: false, firstWeekday: 1)
        #expect(streak.count == 2)
    }
}
