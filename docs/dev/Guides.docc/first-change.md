# Your first change

A short walk-through: look at a screen, find the code behind it, add a test, and commit. It changes no product rule, so it's safe to do on your first day.

## 1. Look at the passport

Build for the simulator as in [Set up your Mac](<doc:setup>), then open the passport on last month:

```sh
xcrun simctl launch booted <bundle id> -sample passport -sampleMonthBack 1
```

The first three weeks are faint dates with no rings: they're before the sample user started. Each month is laid out by ``/Core/PassportCalendar``.

## 2. Read the rule

Open `Core/Sources/Core/PassportCalendar.swift`. It has two functions: ``/Core/PassportCalendar/months(from:today:)`` lists the months from the start day to today, and ``/Core/PassportCalendar/weeks(in:firstWeekday:)`` lays one month out in calendar weeks, with `nil` for days outside it.

Core never calls `Date()` or `Calendar.current`. Everything it needs, including the first day of the week, comes in as a parameter. That's what makes it easy to test.

## 3. Add a test

Open `Core/Tests/CoreTests/PassportCalendarTests.swift` and add a test for a month that starts on a Monday in a calendar whose weeks start on Monday:

```swift
@Test func aMonthStartingOnTheWeeksFirstDayHasNoBlanksBeforeIt() {
    // June 2026 starts on a Monday.
    let month = DayKey(year: 2026, month: 6, day: 1)
    let weeks = PassportCalendar.weeks(in: month, firstWeekday: 2)
    #expect(weeks.first?.first == month)
}
```

The helpers in `Support.swift` make dates readable: `calendar("Europe/London")`, `moment(2026, 6, 1, 9, 0, in: london)`, `clock(9, 30)`.

## 4. Run it

```sh
cd Core && swift test --filter PassportCalendar
```

Then run everything CI runs:

```sh
scripts/ci.sh
```

## 5. Commit

Commit in small steps. Every commit builds and passes the tests. Write the message as a plain sentence about what changed for the user or the code.

```sh
git add Core/Tests/CoreTests/PassportCalendarTests.swift
git commit -m "Test a month that starts on the week's first day"
```

## Where next

- How the pieces fit: [Architecture](<doc:architecture>).
- What you'll usually be asked to do: the [Guides](<doc:sample-screens>).
