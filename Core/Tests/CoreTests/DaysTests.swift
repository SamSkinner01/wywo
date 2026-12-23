import Foundation
import Testing
@testable import Core

/// A trip run in the log: started at `start`, then finished (or ended early) at `end`, in `zone`.
func run(
    _ start: Date,
    _ end: Date,
    zone: String = "America/New_York",
    early: Bool = false,
    trip: UUID = UUID(),
    occurrence: String? = nil
) -> [TripEvent] {
    let occurrence = occurrence ?? OccurrenceID.manual(tripID: trip)
    return [
        .make(.started, trip: trip, occurrence: occurrence, at: start, zone: zone, plannedEnd: max(end, start.addingTimeInterval(60))),
        .make(early ? .endedEarly : .finished, trip: trip, occurrence: occurrence, at: end, zone: zone),
    ]
}

func earnedDays(_ events: [TripEvent], calendar: Calendar) -> [DayKey] {
    Days.earned(TripLog.records(from: events), calendar: calendar).map(\.day)
}

@Suite("Days")
struct DaysTests {
    let ny = calendar("America/New_York")
    let tokyo = calendar("Asia/Tokyo")

    @Test func dayKeysReadAndCount() throws {
        #expect(DayKey(string: "2026-12-23") == DayKey(year: 2026, month: 12, day: 23))
        #expect(DayKey(string: "2026-02-30") == nil)
        #expect(DayKey(string: "26-12-23") == nil)
        #expect(DayKey(string: "2026-12-23x") == nil)
        #expect(!DayKey(year: 2026, month: 13, day: 1).isValid)
        let day = try #require(DayKey(string: "2026-12-31"))
        #expect(day.adding(days: 1) == DayKey(year: 2027, month: 1, day: 1))
        #expect(DayKey(year: 2027, month: 3, day: 1).adding(days: -1) == DayKey(year: 2027, month: 2, day: 28))
        #expect(day.days(to: DayKey(year: 2027, month: 1, day: 10)) == 10)
        #expect(day.weekday == Weekday(5)) // Thursday
    }

    @Test func weeksStartOnTheUsersFirstWeekday() {
        let thursday = DayKey(year: 2026, month: 12, day: 24)
        #expect(thursday.weekStart(firstWeekday: 1) == DayKey(year: 2026, month: 12, day: 20)) // Sunday
        #expect(thursday.weekStart(firstWeekday: 2) == DayKey(year: 2026, month: 12, day: 21)) // Monday
        let sunday = DayKey(year: 2026, month: 12, day: 27)
        #expect(sunday.weekStart(firstWeekday: 1) == sunday)
        #expect(sunday.weekStart(firstWeekday: 2) == DayKey(year: 2026, month: 12, day: 21))
    }

    @Test func tripThatCrossesMidnightCountsForTheDayItEnds() {
        let events = run(moment(2026, 12, 23, 22, 30, in: ny), moment(2026, 12, 24, 7, in: ny))
        #expect(earnedDays(events, calendar: ny) == [DayKey(year: 2026, month: 12, day: 24)])
    }

    @Test func tripEndingAtExactlyMidnightCountsForTheNewDay() {
        let events = run(moment(2026, 12, 23, 22, in: ny), moment(2026, 12, 24, 0, 0, in: ny))
        #expect(earnedDays(events, calendar: ny) == [DayKey(year: 2026, month: 12, day: 24)])
        let justBefore = run(moment(2026, 12, 23, 22, in: ny), moment(2026, 12, 24, 0, 0, in: ny).addingTimeInterval(-1))
        #expect(earnedDays(justBefore, calendar: ny) == [DayKey(year: 2026, month: 12, day: 23)])
    }

    @Test func daylightSavingChangesDontMoveTheDay() {
        // US clocks spring forward on 2027-03-14 at 2:00 AM and fall back on 2027-11-07 at 2:00 AM.
        let spring = run(moment(2027, 3, 13, 23, in: ny), moment(2027, 3, 14, 3, 30, in: ny))
        #expect(earnedDays(spring, calendar: ny) == [DayKey(year: 2027, month: 3, day: 14)])
        let records = TripLog.records(from: spring)
        #expect(records.first?.length == 3.5 * 3600) // 4.5 hours on the clock, one fewer in real time
        let fall = run(moment(2027, 11, 6, 23, in: ny), moment(2027, 11, 7, 1, 30, in: ny).addingTimeInterval(3600))
        #expect(earnedDays(fall, calendar: ny) == [DayKey(year: 2027, month: 11, day: 7)])
    }

    @Test func dayBelongsToTheZoneWhereTheTripEnded() {
        // Ends at 11 PM on the 23rd in New York, which is already the 24th in Tokyo.
        let events = run(moment(2026, 12, 23, 21, in: ny), moment(2026, 12, 23, 23, in: ny), zone: "America/New_York")
        #expect(earnedDays(events, calendar: ny) == [DayKey(year: 2026, month: 12, day: 23)])
        // Reading the log later in Tokyo doesn't move it.
        #expect(earnedDays(events, calendar: tokyo) == [DayKey(year: 2026, month: 12, day: 23)])
    }

    @Test func flyingEastAndWestKeepsEveryEarnedDay() {
        // One trip finishes in New York on the 23rd. The next finishes in Tokyo, where it's the 25th,
        // and the third back in New York on the 25th. Every day stays, and the 25th is earned once.
        let first = run(moment(2026, 12, 23, 9, in: ny), moment(2026, 12, 23, 10, in: ny), zone: "America/New_York")
        let second = run(moment(2026, 12, 25, 9, in: tokyo), moment(2026, 12, 25, 10, in: tokyo), zone: "Asia/Tokyo")
        let third = run(moment(2026, 12, 25, 18, in: ny), moment(2026, 12, 25, 19, in: ny), zone: "America/New_York")
        let days = earnedDays(first + second + third, calendar: ny)
        #expect(days == [DayKey(year: 2026, month: 12, day: 23), DayKey(year: 2026, month: 12, day: 25)])
        // Flying west: a trip that ends in Los Angeles on the 24th, local time, after the Tokyo one.
        let la = calendar("America/Los_Angeles")
        let fourth = run(moment(2026, 12, 24, 20, in: la), moment(2026, 12, 24, 21, in: la), zone: "America/Los_Angeles")
        let all = earnedDays(first + second + third + fourth, calendar: la)
        #expect(all == [DayKey(year: 2026, month: 12, day: 23), DayKey(year: 2026, month: 12, day: 24), DayKey(year: 2026, month: 12, day: 25)])
    }

    @Test func firstTripToFinishEarnsTheDayAndEndedEarlyEarnsNothing() throws {
        let a = run(moment(2026, 12, 23, 8, in: ny), moment(2026, 12, 23, 8, 30, in: ny), early: true)
        let b = run(moment(2026, 12, 23, 9, in: ny), moment(2026, 12, 23, 10, in: ny))
        let c = run(moment(2026, 12, 23, 12, in: ny), moment(2026, 12, 23, 14, in: ny))
        let records = TripLog.records(from: a + b + c)
        let earned = Days.earned(records, calendar: ny)
        #expect(earned.count == 1)
        let day = try #require(earned.first)
        #expect(day.finishedAt == moment(2026, 12, 23, 10, in: ny))
        #expect(day.length == 3600)
        // Every trip, early or not, counts toward time back.
        #expect(TripLog.timeBack(records) == 1800 + 3600 + 7200)
        // Only early returns on a day earn nothing.
        let early = run(moment(2026, 12, 24, 9, in: ny), moment(2026, 12, 24, 10, in: ny), early: true)
        #expect(earnedDays(early, calendar: ny).isEmpty)
    }

    @Test func clockMovedBackwardStillCountsTheDayOnce() {
        // The phone's clock jumped back an hour during the trip: the end is "before" the start.
        let start = moment(2026, 12, 23, 9, in: ny)
        let events = run(start, start.addingTimeInterval(-3600))
        let records = TripLog.records(from: events)
        #expect(records.first?.length == 0)
        #expect(earnedDays(events, calendar: ny) == [DayKey(year: 2026, month: 12, day: 23)])
    }
}

@Suite("Streaks")
struct StreakTests {
    func set(_ days: [Int], month: Int = 12) -> Set<DayKey> {
        Set(days.map { DayKey(year: 2026, month: month, day: $0) })
    }

    let today = DayKey(year: 2026, month: 12, day: 23) // a Wednesday

    @Test func countsEarnedDaysInARow() {
        #expect(Streak.current(earned: set([21, 22, 23]), today: today, restDays: false, firstWeekday: 1).count == 3)
        #expect(Streak.current(earned: set([], month: 12), today: today, restDays: true, firstWeekday: 1).count == 0)
    }

    @Test func todayDoesNotBreakTheStreakBeforeItEnds() {
        let streak = Streak.current(earned: set([20, 21, 22]), today: today, restDays: false, firstWeekday: 1)
        #expect(streak.count == 3)
    }

    @Test func aMissedDayEndsItWithoutRestDays() {
        let streak = Streak.current(earned: set([18, 19, 21, 22, 23]), today: today, restDays: false, firstWeekday: 1)
        #expect(streak.count == 3)
    }

    @Test func firstRestDayCoversButTheSecondInTheSameWeekDoesNot() {
        // Week of Sunday the 20th: the 21st is missed and covered. Missing the 19th falls in the week before.
        let covered = Streak.current(earned: set([15, 16, 17, 18, 20, 22, 23]), today: today, restDays: true, firstWeekday: 1)
        // 21 rests (week of the 20th), 19 rests (week of the 13th): 7 earned days.
        #expect(covered.count == 7)
        #expect(covered.restDays == [DayKey(year: 2026, month: 12, day: 19), DayKey(year: 2026, month: 12, day: 21)])
        // Missing the 21st and the 22nd: both are in the week of the 20th, so the second ends it.
        let broken = Streak.current(earned: set([18, 19, 20, 23]), today: today, restDays: true, firstWeekday: 1)
        #expect(broken.count == 1)
        #expect(broken.restDays.isEmpty)
    }

    @Test func weeksFollowTheUsersFirstWeekday() {
        // Missed Sunday the 20th and Tuesday the 22nd.
        let earned = set([14, 15, 16, 17, 18, 19, 21, 23])
        // Weeks start Sunday: both misses are in the week of the 20th, so the second one ends it.
        #expect(Streak.current(earned: earned, today: today, restDays: true, firstWeekday: 1).count == 2)
        // Weeks start Monday: the 20th is in the week of the 14th, the 22nd in the week of the 21st.
        #expect(Streak.current(earned: earned, today: today, restDays: true, firstWeekday: 2).count == 8)
    }

    @Test func restDaysDontStartAStreak() {
        // Nothing earned yesterday or today; one earned day the day before.
        let streak = Streak.current(earned: set([21]), today: today, restDays: true, firstWeekday: 1)
        #expect(streak.count == 1)
        #expect(streak.restDays == [DayKey(year: 2026, month: 12, day: 22)])
        // Old misses before the first earned day aren't rests.
        #expect(Streak.current(earned: set([23]), today: today, restDays: true, firstWeekday: 1).restDays.isEmpty)
    }

    @Test func notOpenedForTenDays() {
        // Scheduled trips kept running while the app was closed. The streak comes from the log alone.
        let ny = calendar("America/New_York")
        var events: [TripEvent] = []
        for day in 13...22 {
            events += run(moment(2026, 12, day, 9, in: ny), moment(2026, 12, day, 17, in: ny))
        }
        let earned = Set(earnedDays(events, calendar: ny))
        #expect(Streak.current(earned: earned, today: today, restDays: true, firstWeekday: 1).count == 10)
        // Nothing earned in those ten days: the streak is gone, and nothing is invented.
        let old = Set(earnedDays(run(moment(2026, 12, 12, 9, in: ny), moment(2026, 12, 12, 10, in: ny)), calendar: ny))
        #expect(Streak.current(earned: old, today: today, restDays: true, firstWeekday: 1).count == 0)
    }
}
