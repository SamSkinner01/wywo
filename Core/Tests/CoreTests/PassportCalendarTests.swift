import Core
import Testing

@Suite("Passport calendar")
struct PassportCalendarTests {
    let firstTrip = DayKey(year: 2026, month: 11, day: 22)
    let today = DayKey(year: 2026, month: 12, day: 23)

    @Test func monthsRunFromTheFirstTripsToTodays() {
        #expect(PassportCalendar.months(firstTrip: firstTrip, today: today) == [
            DayKey(year: 2026, month: 11, day: 1), DayKey(year: 2026, month: 12, day: 1),
        ])
        let acrossTheYear = PassportCalendar.months(firstTrip: firstTrip, today: DayKey(year: 2027, month: 2, day: 3))
        #expect(acrossTheYear.map(\.month) == [11, 12, 1, 2])
        #expect(PassportCalendar.months(firstTrip: today, today: today) == [DayKey(year: 2026, month: 12, day: 1)])
    }

    @Test func theFirstMonthStartsOnTheFirstTripsDay() {
        let november = PassportCalendar.days(in: DayKey(year: 2026, month: 11, day: 1), firstTrip: firstTrip, today: today)
        #expect(november.map(\.day) == Array(22...30))
    }

    @Test func thisMonthEndsToday() {
        let december = PassportCalendar.days(in: DayKey(year: 2026, month: 12, day: 1), firstTrip: firstTrip, today: today)
        #expect(december.map(\.day) == Array(1...23))
    }

    @Test func aMonthInBetweenIsWhole() {
        let later = DayKey(year: 2027, month: 3, day: 5)
        #expect(PassportCalendar.days(in: DayKey(year: 2026, month: 12, day: 1), firstTrip: firstTrip, today: later).count == 31)
        #expect(PassportCalendar.days(in: DayKey(year: 2027, month: 2, day: 1), firstTrip: firstTrip, today: later).count == 28)
    }

    @Test func aFirstTripTodayShowsOneDay() {
        #expect(PassportCalendar.days(in: today.monthStart, firstTrip: today, today: today) == [today])
    }

    /// Day numbers per week, 0 for a blank.
    private func numbers(_ weeks: [[DayKey?]]) -> [[Int]] {
        weeks.map { $0.map { $0?.day ?? 0 } }
    }

    @Test func weeksStartOnTheUsersFirstWeekday() {
        let november = DayKey(year: 2026, month: 11, day: 1)
        // November 22, 2026 is a Sunday.
        #expect(numbers(PassportCalendar.weeks(in: november, firstTrip: firstTrip, today: today, firstWeekday: 1)) == [
            [22, 23, 24, 25, 26, 27, 28],
            [29, 30, 0, 0, 0, 0, 0],
        ])
        #expect(numbers(PassportCalendar.weeks(in: november, firstTrip: firstTrip, today: today, firstWeekday: 2)) == [
            [0, 0, 0, 0, 0, 0, 22],
            [23, 24, 25, 26, 27, 28, 29],
            [30, 0, 0, 0, 0, 0, 0],
        ])
    }

    @Test func thisMonthsLastWeekStopsAtToday() {
        // December 1, 2026 is a Tuesday; the 23rd is a Wednesday.
        let weeks = PassportCalendar.weeks(in: DayKey(year: 2026, month: 12, day: 1), firstTrip: firstTrip, today: today, firstWeekday: 1)
        #expect(numbers(weeks) == [
            [0, 0, 1, 2, 3, 4, 5],
            [6, 7, 8, 9, 10, 11, 12],
            [13, 14, 15, 16, 17, 18, 19],
            [20, 21, 22, 23, 0, 0, 0],
        ])
        #expect(PassportCalendar.weeks(in: DayKey(year: 2026, month: 10, day: 1), firstTrip: firstTrip, today: today, firstWeekday: 1).isEmpty)
    }

    @Test func monthsOutsideShowNothing() {
        #expect(PassportCalendar.days(in: DayKey(year: 2026, month: 10, day: 1), firstTrip: firstTrip, today: today).isEmpty)
        #expect(PassportCalendar.days(in: DayKey(year: 2027, month: 1, day: 1), firstTrip: firstTrip, today: today).isEmpty)
        #expect(PassportCalendar.days(in: DayKey(year: 2025, month: 12, day: 1), firstTrip: firstTrip, today: today).isEmpty)
    }
}
