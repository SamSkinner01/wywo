# Change what's saved

Users update the app with their trips, stamps and settings already on disk. Every file an older build wrote must still load in a newer one.

## Adding a field

Give the new property a default, and decode it with `decodeIfPresent` in a custom `init(from:)`. ``/WYWO/TripConfig`` does this for two fields added after the first release:

```swift
init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    id = try c.decode(UUID.self, forKey: .id)
    // …
    // Added after milestone 0.
    isOn = try c.decodeIfPresent(Bool.self, forKey: .isOn) ?? true
    // Added after milestone 4.
    unlockKeys = try c.decodeIfPresent(Set<String>.self, forKey: .unlockKeys)
}
```

Choose the default that keeps an old user's behavior the same. A trip saved before `isOn` existed was running, so it reads as on.

## Filling in a value for older data

Sometimes the right value for older data can be worked out. ``/WYWO/Profile/startedOn`` was added after users had already set up, so ``/WYWO/Journey`` fills it in on the next launch from the earliest earned day, and saves it.

## Renaming or replacing a key

Don't rename a key in place. Read the old key as well, as ``/WYWO/Profile`` does for its `goal` key from before there could be several goals:

```swift
if let goals = try? c.decodeIfPresent([String].self, forKey: .goals) {
    self.goals = Self.cleanGoals(goals)
} else {
    let older = try decoder.container(keyedBy: OlderKeys.self)
    goals = Self.cleanGoals([(try? older.decodeIfPresent(String.self, forKey: .goal)) ?? ""])
}
```

## Events are forever

Never change what an existing ``/Core/TripEvent`` field means: the log is never rewritten, so events from every version must keep folding the same way. Add a new optional field instead, and make ``/Core/TripLog/records(from:)`` treat its absence as the old behavior.

## Test it

Add a test that decodes JSON written by the old version. Paste the old file's exact shape into the test as a string.
