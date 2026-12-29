# ``Core``

The app's rules as pure functions: the trip log, days and streaks, schedules, stamps, places, letters and getting back in early.

## Overview

Core is a Swift package with no UI. It imports only Foundation and CryptoKit, so it has no Screen Time, SwiftUI or UIKit code, and its tests run on a Mac in seconds.

Nothing in Core reads the clock. Every function that depends on time takes the moment, the calendar and the time zone as arguments, so a test can pin them: a trip that crosses midnight, a clock change, a user who flies to another time zone. The app, the monitor extension and the tests all call the same functions, so they always agree on what happened.

Trips are an append-only log of ``TripEvent`` values. ``TripLog/records(from:)`` folds it into one ``TripRecord`` per run, and everything else (earned days, the streak, stamps, which place comes back) is worked out from those records, never stored as the only copy.

The Guides explain how these pieces fit: start with “The trip log” and “Days, stamps and places”.

## Topics

### The trip log

- ``TripEvent``
- ``TripLog``
- ``TripRecord``
- ``EventLog``
- ``EventWriter``
- ``EndMethod``

### Running a trip

- ``TripRunMachine``
- ``TripRunState``
- ``TripKey``
- ``OccurrenceID``
- ``HandTrip``

### Schedules

- ``RegularSchedule``
- ``Occurrence``
- ``Weekday``
- ``ClockTime``

### Days and streaks

- ``DayKey``
- ``Days``
- ``EarnedDay``
- ``Streak``
- ``PassportCalendar``
- ``MorningNotice``

### Stamps

- ``Stamping``
- ``StampRecord``
- ``StampDesign``

### Coming back

- ``Returns``
- ``CoverOrder``

### Places and travelers

- ``Place``
- ``PlaceCatalog``
- ``PlaceVisit``
- ``Itinerary``
- ``Traveler``
- ``Travelers``

### Letters

- ``LetterPrompt``
- ``LetterModel``
- ``LetterMaker``
- ``LetterCheck``
- ``GoalText``

### What a trip closes

- ``Websites``

### Getting back in early

- ``UnlockRule``
- ``UnlockSecret``
- ``EmergencyExits``
- ``Resuming``

### Drawing

- ``SVGPath``
- ``PathCommand``
- ``Point2``

### Stable randomness

- ``Seeded``
- ``SplitMix64``
