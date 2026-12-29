# A trip, step by step

Follow one regular trip from the moment it's saved to the stamp. Each step says which process does it.

## A regular trip

1. **Save (app).** ``/WYWO/AppModel/saveRegularTrip(_:)`` checks the schedule (``/Core/RegularSchedule/problems``), the 50-token limit and the activity limit, writes `trips.json`, and calls ``/WYWO/Schedules/register(_:calendar:)``. That registers one repeating daily `DeviceActivitySchedule` per trip, named `trip.<uuid>` by ``/Core/TripKey``. Never one per weekday: three trips on seven days would be 21 activities, over Apple's limit of 20.
2. **Interval starts (monitor).** iOS calls `intervalDidStart` every day at the start time. ``/WYWO/TripEngine/intervalStarted(tripID:now:calendar:)`` loads the trip and asks ``/Core/RegularSchedule/occurrence(inProgressAt:calendar:earlyTolerance:)`` whether today is one of its days. If not, it stops there.
3. **Decide (Core).** ``/Core/TripRunMachine/onStart(current:occurrenceID:)`` compares the run state with this occurrence: begin, reapply or ignore. See [The trip log](<doc:trip-log>).
4. **Block and log (monitor).** ``/WYWO/Shielding/apply(_:)`` puts the trip's selection on its own `ManagedSettingsStore`, named `trip.<uuid>`, and its typed websites on the same store's web filter. The run state is saved, a `started` event with the planned end is appended, and the Darwin ping goes out.
5. **Show (app).** On the ping, or when opened, ``/WYWO/AppModel/refresh(catchUp:)`` re-reads everything. A running trip makes ``/WYWO/AppModel/cover`` return `.out`, so the full-screen Out screen hides the passport until the trip ends.
6. **A blocked app (ShieldConfig).** Opening a blocked app makes iOS ask for a `ShieldConfiguration`. The extension reads `trips.json` and the run states to say until when.
7. **Interval ends (monitor).** ``/WYWO/TripEngine/intervalEnded(tripID:kind:now:timeZone:)`` always clears the store first, the safe direction. Then ``/Core/TripRunMachine/onEnd(current:now:)`` decides whether to append `finished`. The end time is the earlier of now and the planned end, so a late callback never adds time. The engine's `finished` hook schedules the 8:00 AM notice (``/WYWO/MorningNotices``).
8. **Come back (app).** ``/WYWO/Journey/update(records:now:)`` works out earned days (``/Core/Days/earned(_:calendar:)``), gives new ones a place (``/Core/Itinerary/assign(earned:order:ready:visits:)``, saved to `visits/`), and makes the pending return: first of the day, a later trip, or ended early. One unseen run gets a return screen: the latest, unless the run that earned its day is also unseen, which comes back instead so the day's letter isn't skipped (``/Core/Returns/pick(_:seen:earned:calendar:)``). The rest are marked seen. While another trip runs, the return waits behind the Out screen.
9. **Stamp (app).** Press and hold calls ``/WYWO/Journey/stamp(_:now:)``, on the return screen or, after “Stamp later”, from the day's letter in the passport. It writes a ``/Core/StampRecord`` by the user to `stamps/<day>.json` and cancels the morning notice. Earned days before today left unstamped become traveler stamps the next time the app opens (``/Core/Stamping/catchUp(earned:stamps:today:stampForMe:now:)``). No background work is needed.

## A trip started by hand

Go out calls ``/WYWO/AppModel/startManualTrip(until:)``. It writes a ``/WYWO/TripConfig`` with `.manual(start:end:)` timing and registers a one-off activity named `manual.<uuid>`. The end comes from ``/Core/HandTrip/end(backAt:after:calendar:)``: the next time the clock shows the chosen time, today or tomorrow. It must be at least 20 minutes away.

All hand-started trips share one store, named `manual`, and only one runs at a time. Regular trips can run alongside it. When it ends, the monitor stops its activity to free the slot, and the next catch-up deletes its settings and run state.

## Overlapping trips

Each regular trip has its own store and the hand-started trip has the shared one. iOS blocks whatever any active store blocks, so when trips overlap, everything either one blocks stays blocked until its own trip ends.

## Catch-up

Extensions can be killed or skipped, so the app repairs things whenever it becomes active. ``/WYWO/AppModel/refresh(catchUp:)`` with `catchUp: true` does, in order:

1. **Missed ends.** Runs still open after their planned end (``/Core/TripRunMachine/isOverdue(_:now:grace:)``) are finished at their planned end.
2. **Missed starts.** Regular trips that should be running now are started. This is safe because `onStart` ignores runs that already ended, so an ended trip never comes back.
3. **Finished hand-started trips.** Unregistered, with their settings and run state removed.
4. **The shared store.** Emptied if no hand-started trip is running.
5. **Registrations.** Every regular trip that's on is registered again, because registrations vanish when Screen Time access is turned off and on. Activities with no trip are stopped (``/WYWO/Schedules/orphans(keeping:)``).

Missed starts and registrations need Screen Time access; the rest doesn't.
