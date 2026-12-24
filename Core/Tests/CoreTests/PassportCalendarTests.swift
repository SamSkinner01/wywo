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

    @Test func thisMonthShowsTheDaysStillToCome() {
        let december = PassportCalendar.days(in: DayKey(year: 2026, month: 12, day: 1), firstTrip: firstTrip, today: today)
        #expect(december.map(\.day) == Array(1...31))
    }

    @Test func aMonthInBetweenIsWhole() {
        let later = DayKey(year: 2027, month: 3, day: 5)
        #expect(PassportCalendar.days(in: DayKey(year: 2026, month: 12, day: 1), firstTrip: firstTrip, today: later).count == 31)
        #expect(PassportCalendar.days(in: DayKey(year: 2027, month: 2, day: 1), firstTrip: firstTrip, today: later).count == 28)
    }

    @Test func aFirstTripTodayStartsTheMonthToday() {
        #expect(PassportCalendar.days(in: today.monthStart, firstTrip: today, today: today).map(\.day) == Array(23...31))
    }

    @Test func monthsOutsideShowNothing() {
        #expect(PassportCalendar.days(in: DayKey(year: 2026, month: 10, day: 1), firstTrip: firstTrip, today: today).isEmpty)
        #expect(PassportCalendar.days(in: DayKey(year: 2027, month: 1, day: 1), firstTrip: firstTrip, today: today).isEmpty)
        #expect(PassportCalendar.days(in: DayKey(year: 2025, month: 12, day: 1), firstTrip: firstTrip, today: today).isEmpty)
    }
}
