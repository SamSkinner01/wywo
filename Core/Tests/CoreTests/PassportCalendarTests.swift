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

    /// Day numbers per week, 0 for a blank.
    private func numbers(_ weeks: [[DayKey?]]) -> [[Int]] {
        weeks.map { $0.map { $0?.day ?? 0 } }
    }

    @Test func aMonthIsEveryDayInWeeks() {
        // December 1, 2026 is a Tuesday.
        #expect(numbers(PassportCalendar.weeks(in: DayKey(year: 2026, month: 12, day: 1), firstWeekday: 1)) == [
            [0, 0, 1, 2, 3, 4, 5],
            [6, 7, 8, 9, 10, 11, 12],
            [13, 14, 15, 16, 17, 18, 19],
            [20, 21, 22, 23, 24, 25, 26],
            [27, 28, 29, 30, 31, 0, 0],
        ])
    }

    @Test func weeksStartOnTheUsersFirstWeekday() {
        // November 1, 2026 is a Sunday.
        let november = DayKey(year: 2026, month: 11, day: 1)
        #expect(numbers(PassportCalendar.weeks(in: november, firstWeekday: 1)).first == [1, 2, 3, 4, 5, 6, 7])
        #expect(numbers(PassportCalendar.weeks(in: november, firstWeekday: 1)).last == [29, 30, 0, 0, 0, 0, 0])
        let mondayFirst = numbers(PassportCalendar.weeks(in: november, firstWeekday: 2))
        #expect(mondayFirst.first == [0, 0, 0, 0, 0, 0, 1])
        #expect(mondayFirst.last == [30, 0, 0, 0, 0, 0, 0])
        #expect(mondayFirst.count == 6)
    }

    @Test func aFebruaryThatStartsOnTheFirstWeekdayFillsFourRows() {
        // February 1, 2026 is a Sunday.
        let weeks = PassportCalendar.weeks(in: DayKey(year: 2026, month: 2, day: 14), firstWeekday: 1)
        #expect(weeks.count == 4)
        #expect(weeks.allSatisfy { $0.allSatisfy { $0 != nil } })
        #expect(weeks.last?.last == DayKey(year: 2026, month: 2, day: 28))
    }
}
