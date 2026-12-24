import Core
import Foundation
import Testing

@Suite("Going out by hand")
struct HandTripTests {
    let ny = calendar("America/New_York")

    @Test func endsLaterTodayIfThatTimeIsStillAhead() {
        let now = moment(2026, 12, 23, 9, 10, in: ny)
        #expect(HandTrip.end(backAt: clock(10, 30), after: now, calendar: ny) == moment(2026, 12, 23, 10, 30, in: ny))
    }

    @Test func endsTomorrowIfThatTimeHasPassed() {
        let now = moment(2026, 12, 23, 23, 0, in: ny)
        #expect(HandTrip.end(backAt: clock(1, 0), after: now, calendar: ny) == moment(2026, 12, 24, 1, 0, in: ny))
        let sameMinute = moment(2026, 12, 23, 10, 30, in: ny)
        #expect(HandTrip.end(backAt: clock(10, 30), after: sameMinute, calendar: ny) == moment(2026, 12, 24, 10, 30, in: ny))
    }

    @Test func aTimeTheClockSkipsMovesToTheNextOne() throws {
        // On March 8, 2026, New York's clocks jump from 2:00 to 3:00.
        let now = moment(2026, 3, 8, 1, 0, in: ny)
        let end = try #require(HandTrip.end(backAt: clock(2, 30), after: now, calendar: ny))
        #expect(end == moment(2026, 3, 8, 3, 0, in: ny))
        #expect(end.timeIntervalSince(now) == 3600)
    }

    @Test func suggestsAnHourFromNowOnTheNextFiveMinutes() {
        #expect(HandTrip.suggestedBackAt(now: moment(2026, 12, 23, 9, 12, in: ny), calendar: ny) == clock(10, 15))
        #expect(HandTrip.suggestedBackAt(now: moment(2026, 12, 23, 9, 15, in: ny), calendar: ny) == clock(10, 15))
        #expect(HandTrip.suggestedBackAt(now: moment(2026, 12, 23, 23, 58, in: ny), calendar: ny) == clock(1, 0))
        // 11:57 PM rounds up to midnight.
        #expect(HandTrip.suggestedBackAt(now: moment(2026, 12, 23, 22, 57, in: ny), calendar: ny) == clock(0, 0))
    }
}
