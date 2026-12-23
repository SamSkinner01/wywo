import Foundation
import Testing
@testable import Core

@Suite("Clock times and weekdays")
struct ClockTimeTests {
    @Test func rejectsOutOfRangeValues() {
        #expect(ClockTime(hour: 24, minute: 0) == nil)
        #expect(ClockTime(hour: -1, minute: 0) == nil)
        #expect(ClockTime(hour: 0, minute: 60) == nil)
        #expect(ClockTime(hour: 23, minute: 59) != nil)
        #expect(Weekday(0) == nil)
        #expect(Weekday(8) == nil)
        #expect(Weekday.all.count == 7)
    }

    @Test func decodingRejectsOutOfRangeValues() throws {
        let decoder = JSONDecoder()
        #expect(throws: DecodingError.self) {
            try decoder.decode(ClockTime.self, from: Data(#"{"hour":25,"minute":0}"#.utf8))
        }
        #expect(throws: DecodingError.self) {
            try decoder.decode(Weekday.self, from: Data("9".utf8))
        }
        #expect(try decoder.decode(ClockTime.self, from: Data(#"{"hour":7,"minute":30}"#.utf8)) == clock(7, 30))
    }
}

@Suite("Regular schedules")
struct RegularScheduleTests {
    let ny = calendar("America/New_York")

    @Test func validation() {
        #expect(RegularSchedule(days: days(2), start: clock(9), end: clock(9, 19)).problems == [.tooShort])
        #expect(RegularSchedule(days: days(2), start: clock(9), end: clock(9, 20)).problems.isEmpty)
        #expect(RegularSchedule(days: days(2), start: clock(9), end: clock(9)).problems == [.startEqualsEnd])
        #expect(RegularSchedule(days: [], start: clock(9), end: clock(17)).problems == [.noDays])
        // 23:50 to 00:05 crosses midnight but is only 15 minutes.
        #expect(RegularSchedule(days: days(2), start: clock(23, 50), end: clock(0, 5)).problems == [.tooShort])
    }

    @Test func sameDayOccurrence() throws {
        let schedule = RegularSchedule(days: Weekday.all, start: clock(9), end: clock(17))
        let occurrence = try #require(schedule.occurrence(startingOnDayOf: moment(2026, 12, 23, 12, in: ny), calendar: ny))
        #expect(occurrence.start == moment(2026, 12, 23, 9, in: ny))
        #expect(occurrence.end == moment(2026, 12, 23, 17, in: ny))
        #expect(occurrence.startDay == DayKey(year: 2026, month: 12, day: 23))
    }

    @Test func crossesMidnight() throws {
        let schedule = RegularSchedule(days: Weekday.all, start: clock(22, 30), end: clock(7))
        #expect(schedule.crossesMidnight)
        #expect(schedule.nominalMinutes == 8 * 60 + 30)
        let occurrence = try #require(schedule.occurrence(startingOnDayOf: moment(2026, 12, 31, 1, in: ny), calendar: ny))
        #expect(occurrence.start == moment(2026, 12, 31, 22, 30, in: ny))
        #expect(occurrence.end == moment(2027, 1, 1, 7, in: ny))
        #expect(occurrence.startDay == DayKey(year: 2026, month: 12, day: 31))
    }

    @Test func endsAtExactlyMidnight() throws {
        let schedule = RegularSchedule(days: Weekday.all, start: clock(22), end: clock(0))
        let occurrence = try #require(schedule.occurrence(startingOnDayOf: moment(2026, 12, 23, in: ny), calendar: ny))
        #expect(occurrence.end == moment(2026, 12, 24, 0, in: ny))
        #expect(occurrence.end.timeIntervalSince(occurrence.start) == 2 * 3600)
    }

    @Test func startsAtExactlyMidnight() throws {
        let schedule = RegularSchedule(days: Weekday.all, start: clock(0), end: clock(6))
        let occurrence = try #require(schedule.occurrence(startingOnDayOf: moment(2026, 12, 23, 15, in: ny), calendar: ny))
        #expect(occurrence.start == moment(2026, 12, 23, 0, in: ny))
        #expect(occurrence.end == moment(2026, 12, 23, 6, in: ny))
    }

    @Test func inProgressChecksTheWeekdayItStartedOn() throws {
        // 2026-12-25 is a Friday (weekday 6). Friday night 23:00 to 01:00.
        let fridays = RegularSchedule(days: days(6), start: clock(23), end: clock(1))
        let saturdayHalfPastMidnight = moment(2026, 12, 26, 0, 30, in: ny)
        let running = try #require(fridays.occurrence(inProgressAt: saturdayHalfPastMidnight, calendar: ny))
        #expect(running.startDay == DayKey(year: 2026, month: 12, day: 25))

        // Chosen for Saturday only: Friday's late trip doesn't run, and Saturday's hasn't started.
        let saturdays = RegularSchedule(days: days(7), start: clock(23), end: clock(1))
        #expect(saturdays.occurrence(inProgressAt: saturdayHalfPastMidnight, calendar: ny) == nil)
    }

    @Test func notInProgressOnUnchosenDays() {
        // 2026-12-27 is a Sunday (weekday 1). Weekdays only.
        let weekdays = RegularSchedule(days: days(2, 3, 4, 5, 6), start: clock(9), end: clock(17))
        #expect(weekdays.occurrence(inProgressAt: moment(2026, 12, 27, 12, in: ny), calendar: ny) == nil)
        #expect(weekdays.occurrence(inProgressAt: moment(2026, 12, 28, 12, in: ny), calendar: ny) != nil)
    }

    @Test func boundariesAndEarlyTolerance() {
        let schedule = RegularSchedule(days: Weekday.all, start: clock(9), end: clock(17))
        #expect(schedule.occurrence(inProgressAt: moment(2026, 12, 23, 8, 59, in: ny), calendar: ny) != nil)
        #expect(schedule.occurrence(inProgressAt: moment(2026, 12, 23, 8, 57, in: ny), calendar: ny) == nil)
        #expect(schedule.occurrence(inProgressAt: moment(2026, 12, 23, 16, 59, in: ny), calendar: ny) != nil)
        #expect(schedule.occurrence(inProgressAt: moment(2026, 12, 23, 17, in: ny), calendar: ny) == nil)
    }

    @Test func springForwardShortensTheNight() throws {
        // US clocks jump from 2:00 to 3:00 on 2026-03-08.
        let schedule = RegularSchedule(days: Weekday.all, start: clock(22), end: clock(6))
        let occurrence = try #require(schedule.occurrence(startingOnDayOf: moment(2026, 3, 7, in: ny), calendar: ny))
        #expect(occurrence.end.timeIntervalSince(occurrence.start) == 7 * 3600)
    }

    @Test func fallBackLengthensTheNight() throws {
        // US clocks fall back from 2:00 to 1:00 on 2026-11-01.
        let schedule = RegularSchedule(days: Weekday.all, start: clock(22), end: clock(6))
        let occurrence = try #require(schedule.occurrence(startingOnDayOf: moment(2026, 10, 31, in: ny), calendar: ny))
        #expect(occurrence.end.timeIntervalSince(occurrence.start) == 9 * 3600)
    }

    @Test func startInsideTheSpringGapMovesLater() throws {
        // 2:30 AM doesn't exist on 2026-03-08 in New York.
        let schedule = RegularSchedule(days: Weekday.all, start: clock(2, 30), end: clock(5))
        let occurrence = try #require(schedule.occurrence(startingOnDayOf: moment(2026, 3, 8, 12, in: ny), calendar: ny))
        #expect(occurrence.start >= moment(2026, 3, 8, 3, in: ny))
        #expect(occurrence.start < occurrence.end)
    }
}
