# The trip log

Everything the app knows about past and running trips comes from one append-only log. Nothing in it is ever edited or deleted. Totals, streaks, stamps and the screen after a trip are all worked out from it.

## Why a log

Several processes write: the app and the monitor extension. Any of them can be killed halfway through a step, and iOS may call the monitor twice for the same interval, late, or not at all. A log where each event is its own file needs no locks and loses nothing. If two processes record the same fact, reading the log simply keeps one.

## Events

Each entry is a ``/Core/TripEvent``, saved by ``/Core/EventLog`` as `events/<event uuid>.json`, written atomically. There are three kinds (``/Core/TripEvent/Kind``):

| Kind | Written when | Extra fields |
|---|---|---|
| `started` | A trip's interval starts, or the user goes out. | `plannedEnd` |
| `endedEarly` | The user got back in before the end. | `method`: an ``/Core/EndMethod`` |
| `finished` | The interval ended on time. | |

A `started` event on disk:

```json
{
  "at": 818776800,
  "id": "EAF74C9B-D0F5-4324-93C3-5616A3A6D321",
  "kind": "started",
  "occurrenceID": "56B4CF02-3339-4253-A2DB-12C057AFE425",
  "plannedEnd": 818784000,
  "timeZoneID": "America/New_York",
  "tripID": "56B4CF02-3339-4253-A2DB-12C057AFE425",
  "writer": "app"
}
```

Dates use Foundation's default encoding: seconds since 1 January 2001. `timeZoneID` is the zone the phone was in, because a day belongs to the zone where its trip ended. `writer` (an ``/Core/EventWriter``) says which process wrote it, for diagnosing missed starts and ends.

## Runs and occurrence IDs

A trip is a setting (``/WYWO/TripConfig``); a run is one time it happened. Every event carries an occurrence ID naming its run, built by ``/Core/OccurrenceID``:

| Trip | Occurrence ID | Example |
|---|---|---|
| Started by hand | The trip's UUID: it runs once. | `56B4CF02-…-12C057AFE425` |
| Regular | `<trip uuid>@<start day>`: once per chosen day. | `9D1A…E38@2026-12-23` |
| Regular, resumed after an emergency exit | The original's ID, then `+` and a count: a new run that ends when the original was due to. See [Resuming after an emergency exit](<doc:getting-back-in#Resuming-after-an-emergency-exit>). | `9D1A…E38@2026-12-23+1` |

A regular run that crosses midnight keeps the day it started on in its ID. The day it *earns* is the day it ends; see [Days, stamps and places](<doc:product-rules>).

## Folding the log

``/Core/TripLog/records(from:)`` turns events into one ``/Core/TripRecord`` per occurrence. Duplicates are expected, because the app's catch-up and the monitor can both write the same fact:

- The earliest `started` wins.
- The earliest end after it wins, whether `endedEarly` or `finished`.
- An end with no start is ignored.

A record's ``/Core/TripRecord/outcome`` is in progress, finished or ended early, and its ``/Core/TripRecord/length`` is never negative, even if the clock moved backward. ``/Core/TripLog/timeBack(_:)`` adds up every ended record, early or not.

## Run state: making steps idempotent

Reading the whole log is fine for the app but too much for an extension. So each trip also has a small file, `state/<trip uuid>.json`, holding a ``/Core/TripRunState``: the current run's occurrence ID, its phase, when it started and when it's due to end.

```json
{
  "occurrenceID": "DBB838B5-C9AC-4883-A844-D395DB96E2D9",
  "phase": "open",
  "plannedEnd": 819776549.9,
  "startedAt": 819772949.9
}
```

The log stays the truth; run state only lets a process decide quickly whether a start or end has already been handled. The decisions themselves are pure functions in ``/Core/TripRunMachine``, so the app and the monitor always agree:

| Function | Answers |
|---|---|
| ``/Core/TripRunMachine/onStart(current:occurrenceID:)`` | `begin` a new run (finishing a previous one that was never closed), `reapply` the shield to a running one, or `ignore` a run that already ended. |
| ``/Core/TripRunMachine/onEnd(current:now:)`` | `finish` the open run at the earlier of now and its planned end, or `nothing`. |
| ``/Core/TripRunMachine/isOverdue(_:now:grace:)`` | Whether a run is still open well after its planned end: the monitor missed it. |

## Reading is defensive

``/Core/EventLog/readAll()`` skips files that are unreadable, malformed or oversized, and counts them in ``/Core/EventLog/ReadResult/skipped``; the app's testing screen shows the count. Each event must pass ``/Core/TripEvent/isWellFormed``. A skipped file is left alone, never deleted.
