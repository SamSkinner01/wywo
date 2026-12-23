# Milestone 0: prove the risky part

Goal from the build plan: a plain app with no design. Pick apps, start a block, end it by schedule, end it with an NFC tag, show the time. Nothing later matters until the by-hand checks below pass on a real iPhone.

Status: built and compiling; Core tests pass on the Mac and on the iOS simulator. **Nothing here has been run on a device yet.** Blocking, the monitor, the blocked screen and NFC can't be proven in the simulator.

## Targets

| Target | Bundle ID | Job in M0 |
|---|---|---|
| App | `$(BUNDLE_ID_PREFIX)` | Screen Time permission, app picker, start a trip by hand, add regular trips, end early (tap, NFC tag, emergency exit), pair tags, time back, event log |
| MonitorExtension | `.monitor` | Starts and ends trips on schedule with the app closed |
| ShieldConfigExtension | `.shieldconfig` | Blocked screen: "You're out." App name, "closed until 6:00 PM", "Stay out", "Get back in early" |
| ShieldActionExtension | `.shieldaction` | "Stay out" closes the app. "Get back in early" opens our app directly on iOS 26.5+, otherwise posts a notification that opens it |
| Core (package) | | Schedules, the event log, trip records, time back, emergency exits, run-state decisions, unlock tokens |

All four targets have the Family Controls and App Group entitlements. The app also has Core NFC (`TAG` only) and uses `NFCTagReaderSession`.

## How data moves

Everything shared lives in one App Group container:

| File | Written by | Read by |
|---|---|---|
| `trips.json` | App only | Everyone. Trip settings: schedule or hand-started times, the opaque app tokens, the unlock rule |
| `events/<uuid>.json` | App and monitor | App only. The append-only log: `started`, `endedEarly`, `finished`, one file per event |
| `state/<trip>.json` | App and monitor | Everyone. The latest run of each trip: which run, open or closed, planned end |
| `unlock.json` | App only | App only. SHA-256 hashes of paired tags' tokens |
| `settings.json` | App only | Shield action. Testing switch for the blocked screen's button |
| `return-request.json` | Shield action | App only. Which trip's "Get back in early" was tapped, so the app opens on that sheet |

- **Starting.** On schedule, the monitor's `intervalDidStart` reads the trip, checks the weekday the run starts on, applies the block to the trip's named ManagedSettings store, marks the run open, and appends `started`. A trip started by hand does the same from the app, and also registers a one-off schedule so the monitor ends it even if the app is gone.
- **Ending.** The monitor's `intervalDidEnd` always lifts the trip's block; if the run is still open it appends `finished` and closes it. Ending early is the app doing the same with `endedEarly`.
- **Repeats are harmless.** `TripRunMachine` (Core) decides: a second start of an open run re-applies the block and logs nothing; a start of a run that already ended does nothing, so an ended trip never restarts; an end with nothing open does nothing. Duplicate events from the app and the monitor collapse when the log is read (earliest start, earliest end win).
- **Catching up.** Every time the app comes to the front it confirms Screen Time access (see below), ends runs whose planned end passed more than 2 minutes ago, starts regular trips that should be running, re-registers schedules that vanished, removes finished hand-started trips, and stops activities that no longer have a trip.
- **Refreshing.** Extensions post a Darwin notification after writing; a running app reloads.
- **Totals.** Time back, trip records and emergency exits left are always derived from the log, never stored.

Each regular trip has its own named store, and hand-started trips (one at a time) share one. So overlapping trips keep everything either one blocks until its own trip ends (spec 3, proposed). Activity names say which kind a trip is (`trip.<id>` or `manual.<id>`), so the monitor can lift the right block even without reading settings.

Apple limits handled: one activity per trip (never per weekday); regular trips capped at 19 so one slot stays free for a hand-started trip; shortest trip 20 minutes; at most 20 stores in use (Apple allows 50); at most 50 apps and 50 websites per trip; the monitor reads one small file and writes two.

## Decisions I made that you should check

1. **Event log as files, not SwiftData.** The monitor must append events with little memory and possibly while the app is also writing. One JSON file per event needs no locks and no database in the extension. SwiftData can come in for app-only data (letters, stamps) later.
2. **No file protection on trip settings, run state and events.** Otherwise a scheduled trip that starts after a restart, before the phone is first unlocked, couldn't read its settings and wouldn't block. These files hold schedules, opaque app tokens and times; no names, goals or letters. Change `SharedFiles.writingOptions` to revert.
3. **A regular trip saved during its own hours starts at once.** The app catches up any regular trip that should be running.
4. **One hand-started trip at a time.** The spec doesn't say.
5. **A running regular trip can't be deleted** (or it would be a way back in). Editing comes in M2.
6. **Tag format.** One NFC Forum external record, type `wywo:unlock`, payload a 32-byte random token. Anyone who copies the tag can use it, like a house key.
7. **Ways back in for M0:** Just tap, NFC tag, and the emergency exit (3 per calendar month). Waiting 5 minutes and QR codes are M2.
8. **Notification permission is asked at setup** (supervisor, 2026-12-23), not after the first finished trip as the spec says, because the blocked screen's button can depend on notifications. M0 has no setup flow yet, so it asks right after Screen Time access is granted. The button in the app stays as a fallback. Milestone 2 moves it into setup.
9. **Screen Time access is re-asked at every launch** once it has been granted, as Apple's docs say. While it's granted this shows nothing. If it was turned off, the system prompt appears, and our explanation shows if it's declined.
10. **The blocked screen's button opens the app directly on iOS 26.5+**, with a testing switch to force the notification path. Low priority (supervisor, 2026-12-23): the notification route is enough.

## Open questions

1. Confirm decisions 2 to 5 above.
2. Later, not urgent: minimum iOS. Staying at iOS 18 for now, with the notification route on older phones.

Answered: notification permission is asked at setup (decision 8).

## Apple's current documentation vs. the handoff

Checked on 2026-12-23 against Apple's developer documentation, WWDC sessions and staff forum answers, plus the iOS 27.2 SDK. Where only other developers say something, it says so.

**Different from the handoff**

| The handoff says | What's current | What M0 does |
|---|---|---|
| No supported way for a button on the blocked screen to open our app | iOS 26.5 added `ShieldActionResponse.openParentalControlsApp`: "open your parental controls app that is responsible for shielding". Apple doesn't say whether it works for an app like ours that blocks its own user's apps rather than a child's. | Uses it on 26.5+, falls back to the notification, and has a testing switch. Check 5 settles it. |
| The blocked screen allows an icon, colors, short text and two buttons | Also a background blur. Since iOS 26.4 the second button can open a menu of up to three items. | Not used. |
| Usage data from DeviceActivityReport can't leave its extension | Since iOS 26.4 the app itself can read usage with `DeviceActivityData.activityData`, but only with a separate entitlement and the user's "with data access" approval, only one app per phone, and for customers only in the EU. The license (3.3.3(P)) still limits sharing it. | Not used. The handoff's rule still stands for us. |

**Confirmed, or new limits not in the handoff**

| Fact | Source | What M0 does |
|---|---|---|
| At most 20 monitored activities; intervals from 15 minutes to a week | Apple docs | As planned |
| At most 50 named stores per process | WWDC22 session 110336 | Hand-started trips share one store instead of making one each |
| A store shields at most 50 apps (and 50 websites) | Apple docs | Trips with more are refused, with a message |
| Screen Time status reads "not determined" after each launch until `requestAuthorization` is called again; Apple says to call it at every launch | Apple docs | Re-asks at launch once access has been granted |
| The monitor's `intervalDidStart` is only called while the phone is in use | Apple docs | A start may land when the phone is next used. The app also catches up when opened. |
| Registering while inside the interval calls `intervalDidStart` right away | Apple docs | Covered by the run-state rules |
| Core NFC entitlement: only `TAG` is valid now; `NDEF` is rejected on upload | Apple docs, Apple staff | `TAG`, with `NFCTagReaderSession` (the session Apple documents for it) |
| Family Controls entitlement: needed on the app and every extension; development signing works without approval | Apple docs | All four targets have it |
| Removing access voids the chosen app tokens | Apple docs | Check 7. What happens to registered schedules isn't documented. |
| A schedule whose end is earlier than its start (22:00 to 06:00) | Not stated by Apple. How `nextInterval` is computed implies it ends the next morning. Other developers advise using the same date parts on both ends. | Hour and minute on both ends. The event log shows each schedule's next interval so check 6 can confirm it. |
| The monitor extension is killed above about 6 MB of memory | Other developers' crash logs, not Apple | The monitor reads one small file |
| Tokens can expire and be refreshed (iOS 26.5) | Apple docs | Not handled yet. For a later milestone. |

## Risks for later milestones

- The event folder grows by a few files a day. M1 should add compaction (the app folds old events into one snapshot file).
- Time zone changes during a trip, daylight saving and a clock moved backward are only lightly tested. They're M1's job.
- `TripEngine` and the app model have no automated tests, because they call Screen Time APIs directly. M1 could put a protocol in front of shielding and scheduling and test them.

## By-hand checks

### Set up once

1. You need a **paid Apple Developer Program** account signed in under Xcode → Settings → Accounts. A free Personal Team can't sign Family Controls or NFC tag reading; Xcode refuses with "Personal development teams … do not support the Family Controls (Development) capability". Development signing works without the separate distribution entitlement request.
2. Connect and unlock the iPhone (Developer Mode on), then run `scripts/run-on-phone.sh`. It writes `Config/Local.xcconfig` (ignored by git) with your team and bundle IDs under `dev.wywo.<team id>`, lets Xcode register the App IDs and App Group, then builds, installs and opens the app. Run it again after any change, and at least every 7 days if your profiles are short-lived.
3. In the app: **Turn on Screen Time access**, approve. Expect the notification prompt right after; allow it.
4. Take two tags, A and B. **Pair a new tag**, hold tag A. Expect "Tag paired." and "1 tag paired". Don't pair B.
5. Keep the app's **Event log** (bottom of the screen) open in mind: every check below should leave matching `started`, `finished` or `endedEarly` entries there, with who wrote them (`app` or `monitor`).

### 1. A chosen app and a website are blocked, and others aren't

1. **Go out now** → **Choose apps and websites**. Pick one app you can test (for example Podcasts) and, under websites, one site you can visit (for example example.com). Done.
2. **To get back in early**: Just tap. Tap **20 minutes**.
3. Open the chosen app. Expect the blocked screen: "You're out.", "Podcasts is closed until …", **Stay out** and **Get back in early**.
4. Open the chosen site in Safari. Expect it blocked.
5. Open a different app and a different site. Expect both to work.
6. Make a phone call, or at least open Phone. Expect it to work. If the picker let you choose Phone, try once with Phone chosen too and note what happens: calls must never be blocked.
7. In our app, **Get back in early** → **Get back in now**. Expect the app and site to open again, and an `endedEarly (justTap) by app` event.

### 2. A scheduled trip starts and ends with the app force-quit

Apple only calls the monitor's start while the phone is in use, so keep using the phone around **Out at**.

1. **Add a trip**: name "Test", one app, today's weekday only, **Out at** 3 minutes from now, **Back at** 20 minutes after that. **Save trip**.
2. Force-quit our app (swipe it away in the app switcher).
3. After **Out at**, open the chosen app. Expect it blocked.
4. After **Back at**, open it again. Expect it to work.
5. Open our app → **Event log**. Expect `started by monitor` and `finished by monitor` for the run named `<trip id>@<today's date>`.

### 3. It still works after restarting the phone

1. Add a trip starting in about 10 minutes, 20 minutes long. Force-quit our app.
2. Restart the phone and unlock it. Expect the trip to start and end on time, as in check 2.
3. Again, but restart and **don't unlock** until a few minutes after **Out at**. Then unlock and open the chosen app. Expect it blocked, perhaps after a moment. (This checks decision 2.)
4. Start a 20-minute trip by hand, restart the phone mid-trip, unlock. Expect the app still blocked, and unblocked at the end.

### 4. The right tag ends the block, and a different tag doesn't

1. **To get back in early**: Tap an NFC tag. Tap **20 minutes**.
2. **Get back in early** → **Scan my tag**, hold tag **B**. Expect "That's not your paired tag." The app stays blocked.
3. Again with tag **A**. Expect "Welcome back.", the app unblocked, and `endedEarly (nfcTag) by app`.
4. Optional: with **Forget all tags**, then a new trip with the tag rule, expect "No tag is paired yet…", and the emergency exit still offered.

### 5. The blocked screen's button leads to our app

On iOS 26.5 or later (Settings → General → About):

1. Start a trip by hand. Open the blocked app. Tap **Get back in early** on the blocked screen.
2. Expect our app to open straight onto the "Want to get back in early?" sheet for that trip. **If it doesn't, tell me what happened**: Apple doesn't say whether this works for apps like ours.
3. Optional (low priority): in our app, under **For testing**, turn off **Blocked screen button opens the app**, and repeat from step 1 for the notification route below.

The notification route (iOS 26.4 and earlier, or with the switch off):

1. Open the blocked app and tap **Get back in early**.
2. Expect the blocked app to close and a notification, "Want to get back in early?", to appear.
3. Tap it. Expect our app to open on that trip's sheet.
4. With notifications turned off in Settings, expect the button to close the app and nothing else (open question 1).

### 6. A trip that crosses midnight starts and ends correctly

1. Add a trip for today's weekday only: **Out at** 11:50 PM, **Back at** 12:10 AM. The form says "Ends the next day." In **Event log** → **Registered with the system**, expect its next interval to run from 23:50 today to 00:10 tomorrow. Force-quit our app.
2. At 11:51 PM, expect the chosen app blocked. At 12:11 AM, expect it to work.
3. Event log: the run is named with **yesterday's** date (the day it started), `started by monitor`, `finished by monitor`.
4. Optional: a trip for **tomorrow's** weekday only, 11:50 PM to 12:10 AM. Expect nothing at 11:50 PM tonight.

### 7. Removing Screen Time access is noticed and explained

1. With a regular trip saved, open Settings → Screen Time, find our app in the apps with Screen Time access, and turn it off.
2. Return to our app. The system may ask for Screen Time access again (the app re-asks at launch, as Apple advises). Decline it. Expect: "Screen Time access was turned off, so trips can't close apps. Turn it back on to keep going." and **Turn on Screen Time access**.
3. Note whether any app that was blocked is now open (expected: blocks are lifted by the system).
4. Tap **Turn on Screen Time access**, approve. Expect the regular trip to start at its next **Out at** (registrations are restored on return).
