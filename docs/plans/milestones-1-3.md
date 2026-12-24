# Milestones 1 to 3: plan

The supervisor asked on 2026-12-23 to build the app out while the Apple Developer membership activates.
Milestone 0's by-hand checks haven't been run yet, because the device build needs the paid membership.
Anything below that depends on blocking working on a real phone carries that risk.

Milestones 1 to 3 need no account beyond the one for device builds. Milestone 5 (friends, reports) and
milestone 6 (strangers) need an iCloud container and the admin role set up by the supervisor first.
Milestone 4 (generated letters) needs an Apple Intelligence phone to check by hand.

## Order

1. **Core logic** (milestone 1): days, streaks, rest days, stamps, place order, stamp parts, the 8:00 AM
   notice, and an SVG path reader for the drawings. All tested in `Core`, with the clock, calendar and time
   zone passed in.
2. **Design system**: bundled fonts, colors, buttons, cards, switches, the three travelers and the stamp
   drawn from the designs' SVG paths.
3. **Screens** (milestone 2): setup, out now, getting back in early, the return letter, the stamp, the
   passport, settings, regular trips, the trip editor, tags and codes, the traveler's 12:01 stamp.
4. **Places and letters** (milestone 3): all ready places, the postcard side with credits, all three
   travelers, the stamp maker.

## Storage

- Trips stay as they are: settings and the event log in the App Group.
- **Stamps** and **place visits** are small per-day JSON files in the App Group (`stamps/2026-12-23.json`,
  `visits/2026-12-23.json`). The monitor needs to know whether a day is stamped before it schedules the
  8:00 AM notice, without reading a whole log.
- The place order and the stamp seed are saved once in the App Group.
- The goals and the settings switches are small preferences in the App Group. Who went out isn't saved:
  it's worked out again from the trip and the seed.
- This means SwiftData isn't used yet. Everything so far is a small log or a single value, and the
  extensions must read some of it. **Decision for the supervisor to confirm.**

## Changed by the supervisor (2026-12-23)

These replace SPEC "Setup" steps 1 and 4.

- **Nobody chooses a traveler.** Each trip gets Penny, Walt or Dot at random. Setup's last step and the
  settings row now introduce all three instead of offering a choice.
- **Up to three goals.** Setup and settings take one to three "I want to" lines. The "you're out" screen
  and the "Did you get to…?" question each use one of them, picked at random per trip or per day.

How the random pick works:

- Any of the three can go on any trip (supervisor, 2026-12-23). Where Walt or Dot hasn't written a
  place's letter yet, they send a short line that names the place and adds no fact. Those lines are DRAFT.
- The pick is seeded by the trip, so every screen agrees, nothing is saved, and it doesn't change if the
  trip ends early. A day's stamp belongs to the traveler of the trip that earned it.
- The monitor's 8:00 AM notice names nobody ("Yesterday's stamp is in"), because it can't tell which trip
  earned the day without reading the whole log. The app's own notice still names them. The monitor's line
  is a DRAFT.

- **While a trip runs, the app is only the "out" screen** (supervisor, 2026-12-23). The passport and its
  stamps come back when the trip ends. The design's "Stay out" button, which went back to the passport, is
  gone; "Call <traveler> home early" stays, and leads to the trip's own way back in.

## Decisions made while building (please confirm)

1. The passport is the home screen. The design has no "go out" button, so the passport gets one, which
   offers 20 minutes, 1 hour or 2 hours.
2. While a trip runs, the app opens on "<traveler>'s out". Its picture shows the place the trip is heading
   to, for the day it ends on: the next one in the user's order, or that day's place if it's already
   earned. Showing it doesn't use it up.
3. A regular trip can't be edited, switched off or deleted while it's running, so none of those becomes
   a way back in.
4. A trip that ends at exactly 12:00 AM counts for the day that starts at that moment, following "a trip
   that crosses midnight counts for the day it ends".
5. "Stamp for me" off: days that end unstamped get a blank record, so turning it back on later doesn't
   stamp old days.
6. The return visit on day 100 goes back to the first place.
7. When places run out: café, park bench and post office stamps, in turn, with a line saying more
   places are coming.
8. "Did you get to…?" is asked on every third earned day, about one goal, if there are any.
9. The 8:00 AM notice is scheduled by whoever sees the trip finish (the monitor, or the app catching up).
   Its text can't include the streak count when the monitor writes it, because the monitor must not read
   the whole log.
10. Only one tag or code of each kind is needed: any paired NFC tag ends an "NFC tag" trip, any paired
    QR code ends a "QR code" trip.

## Open questions

1. The return visit's letter, and the everyday stamps' letters, aren't written. Placeholder lines are
   marked `DRAFT` in the code until you write or approve them.
2. Walt and Dot have letters for Cape Hatteras only. Until more are written, their other place days use
   the DRAFT line described above.
3. Lines for later trips of the day and for trips ended early aren't in the designs. Drafts are marked.
4. Photos: only Cape Hatteras's is in the handoff. The other 17 ready places show their drawing on the
   postcard side until the photos are added. Should I fetch them from the Commons pages in `places.json`?
5. The friends and strangers rows in settings are left out until milestones 5 and 6.

## Risks

- Fonts: Big Shoulders Display, Instrument Sans and Shantell Sans are bundled as static files from
  Google Fonts, with their OFL licenses.
- Layout must hold up at the largest text sizes: every screen scrolls, and buttons stay reachable.
- Press-and-hold needs a VoiceOver action that does the same.
