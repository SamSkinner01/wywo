# Change a rule in Core

Core holds the product's rules as pure functions. Changing one means changing a function and its tests, and nothing else.

> Important: Rules about days, stamps, streaks, places and letters are product decisions. Change one only when the product owner has agreed, and record it in [Decisions](<doc:decisions>) if it differs from the spec.

## The rules of Core

- **No clock.** Never call `Date()`, `Date.now` or `Calendar.current`. Take `now: Date` and `calendar: Calendar` as parameters. The app and the extensions pass the real ones; tests pass fixed ones.
- **No UI or Screen Time.** Core imports Foundation and CryptoKit only. Anything about shields, schedules or views belongs in `Shared/` or `App/`.
- **Sendable values.** Types are value types that conform to `Sendable`, so any process or actor can use them.
- **Documented.** Every public declaration gets a doc comment; it becomes the [reference](<doc:/Core>). See [Write documentation](<doc:writing-docs>).

## Steps

1. Find the rule in the [Core reference](<doc:/Core>), or search this site.
2. Write a failing test first, in the matching file in `Core/Tests/CoreTests/`. Use the helpers in `Support.swift`:

| Helper | Makes |
|---|---|
| `calendar("America/New_York", firstWeekday: 2)` | A Gregorian calendar fixed to one zone. |
| `moment(2026, 12, 23, 9, 10, in: ny)` | A wall-clock moment in that calendar's zone. |
| `clock(10, 30)` | A ``/Core/ClockTime``. |
| `days(2, 3, 4, 5, 6)` | A set of ``/Core/Weekday``s. |

3. Cover the edges where they could matter: midnight, a clock change, a time zone change, the first weekday, an empty log.

```swift
@Test func aTimeTheClockSkipsMovesToTheNextOne() throws {
    let ny = calendar("America/New_York")
    // On March 8, 2026, New York's clocks jump from 2:00 to 3:00.
    let now = moment(2026, 3, 8, 1, 0, in: ny)
    let end = try #require(HandTrip.end(backAt: clock(2, 30), after: now, calendar: ny))
    #expect(end == moment(2026, 3, 8, 3, 0, in: ny))
}
```

4. Change the code until the test passes. Run all of Core's tests:

```sh
cd Core && swift test
```

5. If the public API changed, check its doc comments and run `scripts/build-docs.sh`. A new type also goes in a topic on `Core.docc/Core.md` (see <doc:writing-docs>).
6. Run `scripts/ci.sh` before pushing.
