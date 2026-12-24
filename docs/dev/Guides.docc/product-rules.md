# Days, stamps and places

These rules are the product. All of them live in Core, take the calendar and time zone as inputs, and have tests with fixed dates and zones. Change them only with the product owner's agreement.

## Which day a trip earns

A trip belongs to the local day it finished, in the time zone where it finished: ``/Core/Days/day(endingAt:timeZoneID:calendar:)``. So:

- A trip from 11 PM to 1 AM counts for the second day.
- Flying to another time zone later never moves or removes a day that was earned.
- The first trip to finish on a day earns it. Later trips that day earn nothing new.
- A trip ended early earns nothing, but its time still counts toward time back.

``/Core/Days/earned(_:calendar:)`` returns one ``/Core/EarnedDay`` per earned day, oldest first. ``/Core/DayKey`` is the type for a calendar day: once made, it doesn't depend on a time zone.

## Streaks and rest days

``/Core/Streak/current(earned:today:restDays:firstWeekday:)`` counts earned days in a row up to today. Today doesn't break the streak before it's over.

With rest days on, one missed day per calendar week is covered: it keeps the streak going but adds nothing to the count. A second missed day in the same week ends the streak. Weeks start on the user's first weekday. Resetting a streak never removes stamps.

## Stamps

| Who | When | Record |
|---|---|---|
| The user | Press and hold, any time until the earned day is over. | ``/Core/StampRecord/By/user`` |
| The traveler | At 12:01 AM, for an earned day nobody stamped, if “Stamp for me” is on. | ``/Core/StampRecord/By/traveler`` |
| Nobody | Same, with “Stamp for me” off: the day stays earned but blank. | ``/Core/StampRecord/By/blank`` |

``/Core/Stamping/canStamp(_:earned:stamps:today:)`` says whether the user can still press a day. ``/Core/Stamping/catchUp(earned:stamps:today:stampForMe:now:)`` writes the records for days that slipped by. It runs whenever the app opens, however long it's been, so nothing has to run at midnight. If two records exist for a day, ``/Core/Stamping/resolve(_:)`` keeps the user's.

### How a stamp looks

``/Core/StampDesign`` builds each stamp from parts (frame, ink, fill, detail line and a slight turn), seeded by place and user with ``/Core/SplitMix64``. A stamp always looks the same, and two users' stamps for the same place differ. Drawings are the designs' SVG path data, read by ``/Core/SVGPath``.

## Places

- **Order.** Each user gets the places shuffled once, from their seed, and keeps that order (``/Core/Itinerary/extend(_:with:seed:)``). Places added in an update join the end; places already in the order never move.
- **Once each.** Every place with `status: "ready"` is used once, in order (``/Core/Itinerary/nextVisit(for:order:ready:visits:)``).
- **Day 100.** The first place comes back once, as a gold return visit (``/Core/Itinerary/returnVisitNumber``).
- **After that.** Everyday stamps take turns: café, park bench, post office (``/Core/Itinerary/everyday``). Places are never silently repeated.
- **Fixed once seen.** ``/Core/Itinerary/assign(earned:order:ready:visits:)`` gives each earned day a ``/Core/PlaceVisit`` saved to disk; a day's place never changes afterwards.

## Travelers

Nobody chooses who goes out. ``/Core/Travelers/forTrip(_:seed:)`` picks Penny, Walt or Dot from the run's occurrence ID and the user's seed. Every screen that asks gets the same answer, now or later, with nothing saved, and it doesn't change if the trip ends early or another trip earns the day.

## The morning notice

When a trip finishes, a notice is scheduled for 8:00 AM the next day, unless the day gets stamped first. If 8:00 AM falls inside a regular trip, it moves to that trip's end (``/Core/MorningNotice/fireDate(forEarned:calendar:busy:)``). The monitor's version names nobody, because it can't tell which trip earned the day without reading the whole log. When the app opens that day it replaces it with one from the right traveler, with the streak in it.

## Letters

Every ready place ships with a written letter from each traveler in `places.json`. Generated letters are built but switched off for version 1 (``/WYWO/LetterWriter/enabled``): ``/Core/LetterPrompt`` says what the on-device model is told, ``/Core/LetterMaker`` asks, tidies and retries, and ``/Core/LetterCheck`` rejects a letter over 160 characters, with a number not in the fact, naming another place, close to a recent one, or empty. The time back is always worked out in code, never written by a model.
