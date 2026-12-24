# Architecture

The app writes trip settings and registers schedules with iOS. iOS wakes the monitor extension when a trip starts or ends. All four processes write to one shared folder, and the app reads it all and works out what to show.

![Four processes, one shared folder. Each links the Core package; nothing in Core touches the screen, the clock or Screen Time.](architecture)

## The four processes

### App

Owns every screen. ``/WYWO/AppModel`` (main actor, `@Observable`) loads the shared files, runs catch-up, and starts, changes and ends trips. ``/WYWO/Journey`` turns the log into earned days, stamps, visits and the screen to show after a trip. See [The app layer](<doc:app-layer>).

### Monitor extension

A `DeviceActivityMonitor` subclass, `MonitorExtension`. On `intervalDidStart` and `intervalDidEnd` it calls ``/WYWO/TripEngine``, which applies or lifts the shield and appends an event, then posts a Darwin notification so a running app refreshes. When a trip finishes it schedules the 8:00 AM notice, because the app may not be running.

### ShieldConfig extension

A `ShieldConfigurationDataSource`, `ShieldConfigurationExtension`. Returns the blocked screen: an envelope icon, “You're out.”, which app is closed until when (the latest planned end among running trips that block it), and two buttons, “Stay out” and “Back in”. Apple allows only an icon, colors, short text and two buttons here.

### ShieldAction extension

A `ShieldActionDelegate`, `ShieldActionExtension`. “Stay out” closes the shield. “Back in” writes ``/WYWO/ReturnRequest`` to the shared folder, then opens the app directly on iOS 26.5 and later, or posts a local notification that opens it. See [Getting back in early](<doc:getting-back-in>).

## How they talk

- **Files.** One App Group folder of small JSON files. Every write is atomic, so a reader sees the old file or the new one, never half of one. See [Files on disk](<doc:files>).
- **Darwin notifications.** After an extension changes the files it calls ``/WYWO/SharedFilesChanged/post()``. ``/WYWO/AppModel`` observes the notification and calls ``/WYWO/AppModel/refresh(catchUp:)``.
- **Local notifications.** The blocked screen's button and the morning notice reach the user through `UNUserNotificationCenter`. Tapping one routes through ``/WYWO/AppDelegate``.
- **Nothing else.** No server, no CloudKit in version 1, no background tasks. When the app opens, catch-up repairs anything that was missed.

## Five rules that shape everything

1. **The trip log is the truth.** Trips are an append-only list of events: started, ended early, finished. Totals, streaks and stamps are worked out from it, never stored as the only copy. See [The trip log](<doc:trip-log>).
2. **Core is pure.** Every date, streak, stamp and place rule takes the clock, calendar and time zone as inputs, so it can be tested with fixed dates and zones.
3. **Extensions are tiny and may die.** They read one trip, apply or lift a shield, and append an event. They have little memory and can be killed at any moment.
4. **Every step can run twice.** The app and the monitor may both act on the same interval. Starts and ends are idempotent, and reading the log tolerates duplicates.
5. **Text, access and offline.** All user-facing text sits in String Catalogs; every screen supports VoiceOver, Dynamic Type and Reduce Motion; everything works offline without an account.
