# Files on disk

Everything the processes share lives in the App Group folder as small JSON files, written atomically with sorted keys by ``/WYWO/SharedFiles``.

> Note: The folder is written without file protection (``/WYWO/SharedFiles/writingOptions``), so a scheduled trip can still start after the phone restarts but before it's first unlocked. It holds only schedules, opaque tokens and times.

## The App Group folder

| Path | Contents | Written by | Read by |
|---|---|---|---|
| `trips.json` | `[TripConfig]`: every trip's settings | App | Everyone |
| `events/<uuid>.json` | One ``/Core/TripEvent`` per file | App, Monitor | App |
| `state/<trip uuid>.json` | ``/Core/TripRunState``: the trip's latest run | App, Monitor | Everyone |
| `profile.json` | ``/WYWO/Profile``: start day, goals, settings, whether Show me around was offered, place order, seed | App | App, Monitor |
| `stamps/<yyyy-mm-dd>.json` | ``/Core/StampRecord`` | App | App, Monitor |
| `visits/<yyyy-mm-dd>.json` | ``/Core/PlaceVisit`` | App | App |
| `unlock.json` | Paired tag and code hashes, with names | App | App |
| `settings.json` | ``/WYWO/SharedSettings`` | App | ShieldAction |
| `return-request.json` | ``/WYWO/ReturnRequest`` | ShieldAction | App |

Extensions never read the whole event log.

## Examples

A trip started by hand, in `trips.json`. The selection is Apple's opaque encoding of the chosen apps; nothing can read names out of it.

```json
{
  "id": "DBB838B5-C9AC-4883-A844-D395DB96E2D9",
  "isOn": true,
  "name": "Work hours",
  "selection": "(opaque FamilyActivitySelection data)",
  "timing": { "manual": { "end": 819776549.9, "start": 819772949.9 } },
  "unlockKeys": ["1b0bbfd7…"],
  "unlockRule": "nfcTag"
}
```

A day's stamp and visit:

```json
{ "at": 819648060, "by": "user", "day": { "day": 22, "month": 12, "year": 2026 } }
{ "day": { "day": 23, "month": 12, "year": 2026 }, "kind": "place", "number": 17, "placeID": "ushuaia" }
```

The profile:

```json
{
  "goals": ["Learn guitar", "Sleep better"],
  "placeOrder": ["monteverde", "flam", "mostar", "…"],
  "restDays": true,
  "seed": 1,
  "seenReturns": ["6BA69ABE-C817-4E26-828B-053D1FF7C2CC", "…"],
  "setupDone": true,
  "stampForMe": true,
  "stampThunk": true,
  "startedOn": { "day": 22, "month": 11, "year": 2026 },
  "tourOffered": true
}
```

## The app's own storage

Values only the app needs live in `UserDefaults`: Go out's last selection (`manualSelection`) and way back in (`manualUnlockRule`), the running 5-minute waits (`waitEnds`), and whether Screen Time access was ever granted (`hadScreenTimeAccess`). Generated letters, switched off in version 1, would be kept in `letters.json` in the app's Application Support folder.

## Reading is defensive

Files from disk are never trusted:

- ``/Core/EventLog/readAll()`` skips unreadable, malformed or oversized events and counts them.
- Day files over 4 KB are ignored (``/WYWO/DayFileStore``).
- ``/Core/Place/isWellFormed`` checks the shipped places, so a bad edit never reaches the screen.
- If two processes saved the same day, ``/Core/Stamping/resolve(_:)`` and ``/Core/Itinerary/resolve(_:)`` pick one predictably.

## Changing what's saved

Old files must always load: see [Change what's saved](<doc:saved-data>).
