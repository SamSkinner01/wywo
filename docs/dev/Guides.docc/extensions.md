# Work on an extension

The three extensions are each one small file: `MonitorExtension`, `ShieldConfigurationExtension` and `ShieldActionExtension`. They have little memory, iOS may kill them at any time, and they can't show UI beyond what Apple allows.

## Keep them tiny

- Parse what iOS gave you, such as the activity name with ``/Core/TripKey/parse(activityName:)``.
- Read the one or two small files you need: a trip from ``/WYWO/TripConfigStore``, run states from ``/WYWO/RunStateStore``. Never read the whole event log.
- Call into Shared (``/WYWO/TripEngine``, ``/WYWO/Shielding``) and return.
- Put any decision in Core or Shared, so the app's catch-up makes the same one when the extension didn't run.

## Lift blocks when in doubt

If an extension can't reach the shared folder, it still lifts the block when an interval ends. A trip that ends too early is a small problem; a block that never lifts is a big one.

## Debugging

Extensions only run on a real iPhone with a signed build.

- **Logs.** Use ``/WYWO/Log``: `Log.trips`, `Log.files` or `Log.letters`. The subsystem is the target's bundle ID. Watch them in Console.app with the phone selected, filtered by that subsystem.
- **The testing screen.** In debug builds and TestFlight uploads, Settings, For testing shows the event log, which process wrote each event, what's registered with the system and when it next fires, and how many event files were skipped.
- **Missed callbacks.** If the monitor didn't run, the next time the app opens its catch-up writes the missing events with `writer: app`. A run whose events all say `app` means the monitor never ran for it.

![The For testing screen, showing the event log](testing)

## Never say it works without a phone

Blocking, the monitor, the shields, NFC and notifications can't be proven in the simulator or by tests. Don't call a change to them working until it has been checked on a device.
