# Getting back in early

Each trip has one way back in, its ``/Core/UnlockRule``: just tap, wait 5 minutes, tap an NFC tag, or scan a QR code. An emergency exit is always offered on top, three per calendar month (``/Core/EmergencyExits``).

## From the blocked screen to the app

Apple gives no supported way for a blocked screen's button to open an app before iOS 26.5. So:

1. The button runs `ShieldActionExtension`. It writes a ``/WYWO/ReturnRequest`` (the trip and the time) to `return-request.json`.
2. On iOS 26.5 and later, with ``/WYWO/SharedSettings/shieldButtonOpensApp`` on, it answers `.openParentalControlsApp`, which opens the app. Otherwise it posts a local notification, “Want to get back in early?”, through `ReturnNotification`.
3. The app opens, directly or from the notification, and ``/WYWO/AppModel/openEndEarly(tripID:)`` shows ``/WYWO/GetBackInScreen`` for that trip. A request older than two minutes (``/WYWO/ReturnRequest/freshFor``) is ignored: the user has moved on.

The Out screen's “Call … home early” link opens the same screen without the blocked screen.

## The rules

| Rule | What the user does | Code |
|---|---|---|
| Just tap | Taps once. | ``/WYWO/AppModel/endEarly(_:method:)`` |
| Wait 5 minutes | Starts a countdown, then taps when it's done. | ``/WYWO/AppModel/startWait(for:)``, ``/WYWO/AppModel/waitEnd(for:)`` |
| NFC tag | Holds the phone to a paired tag. | ``/WYWO/AppModel/endEarlyWithTag(_:)``, ``/WYWO/NFCTagSession`` |
| QR code | Scans a paired code. | ``/WYWO/AppModel/endEarlyWithCode(_:payload:)`` |

### The 5-minute wait

The wait's end is kept per run, in `UserDefaults` under `waitEnds`, keyed by occurrence ID. Leaving the app doesn't stop it, and it survives the app being closed. “Never mind, stay out” clears it (``/WYWO/AppModel/cancelWait(for:)``). Nothing happens when it's up and no notification is sent: if the user doesn't come back and tap, the trip runs on.

### Tags and codes

A tag or code holds a 32-byte random token from ``/Core/UnlockSecret/makeToken()``. The phone stores only its SHA-256 hash (``/Core/UnlockSecret/hash(_:)``), in `unlock.json`, with a name the user chose:

```json
{
  "tagHashes": ["1b0bbfd7…", "8e55c95d…"],
  "codeHashes": ["5a79493e…"],
  "names": { "1b0bbfd7…": "Desk", "8e55c95d…": "Front door", "5a79493e…": "Fridge" }
}
```

- An NFC tag carries the token in an NDEF record of type `wywo:unlock` (``/Core/UnlockSecret/nfcRecordType``).
- A QR code the app makes reads `wywo-unlock:` (``/Core/UnlockSecret/qrPrefix``) followed by the token in URL-safe base64 without padding.
- A QR code the user already had can be paired too, from Tags and codes, “Scan one you have”. It stands for the SHA-256 of its text with a fixed prefix (``/Core/UnlockSecret/token(fromScanned:)``), so the same code always gives the same token, and only that token's hash is stored, as for the others. Any copy of the code works. Scanning to get back in uses the same function, so both kinds end a trip the same way. ``/WYWO/AppModel/pairScannedCode(_:)`` refuses one that's already paired.
- A trip's ``/WYWO/TripConfig/unlockKeys`` lists the hashes that end it. `nil` means any paired key of its kind.
- ``/Core/UnlockSecret/verdict(for:paired:chosen:)`` answers accepted, not for this trip, or not paired, so the app can say which. If none of a trip's chosen keys is still paired, ``/Core/UnlockSecret/accepted(paired:chosen:)`` falls back to all paired keys, so forgetting a tag never strands a trip.
- A trip can use the tag or code rule only while one of its kind is paired (``/Core/UnlockRule/isUsable(pairedTags:pairedCodes:)``, ``/WYWO/AppModel/canUse(_:)``). Going out, saving a trip and switching one on are refused otherwise, and setup refuses those rules because nothing can be paired yet. On screen, ``/WYWO/UnlockRulePicker`` says none is paired in place of the option's reason, and ``/WYWO/UnpairedRuleNote`` sits above the pinned Go out or Save trip button, which stays off, so it's seen without scrolling. Forgetting the last tag or code is refused while a regular trip that's on needs it (``/WYWO/AppModel/tripsNeedingLast(_:)``). A trip saved before this rule can still be in that state; its card says only an emergency exit can end it.

### Writing a tag

``/WYWO/NFCTagSession`` connects, checks the tag is NDEF and writable with room for the record, then writes. If the tag is lost mid-command (connection lost, retry exceeded, a bad response, or a write cut short, which Core NFC reports as a tag update failure), it asks the user to hold still and polls again, up to three times, without closing the sheet. Other failures close it with a message. The last failure's Core NFC error, with the error under it, is shown under For testing (``/WYWO/AppModel/lastNFCProblem``); it never includes the token.

## Ending the run

``/WYWO/TripEngine/endEarly(tripID:kind:method:now:timeZone:)`` clears the trip's store, appends an `endedEarly` event with the ``/Core/EndMethod``, and closes the run state. The trip's time still counts toward time back, but it earns no stamp.

## Resuming a trip ended early

A regular trip ended early can be resumed until its scheduled end, however it ended: by its own way back in or by an emergency exit. Trips started by hand can't.

1. ``/Core/Resuming/resumable(_:tripID:schedule:now:calendar:)`` decides. The trip's latest run must have ended early, with any ``/Core/EndMethod``, its scheduled occurrence must still be under way, and at least ``/Core/Resuming/minimumLeft`` must be left: 20 minutes, the shortest trip, so every stamp still takes that long.
2. ``/WYWO/AppModel/resumable(now:)`` lists what can be resumed, for ``/WYWO/ResumeButton`` on the passport and on the ended-early letter.
3. ``/WYWO/AppModel/resume(_:)`` calls ``/WYWO/TripEngine/resume(_:now:timeZone:)``. It applies the trip's store again, opens a run state and appends `started` for a new run, `<original>+1`, ending at the scheduled end. The trip's daily activity is still registered, so the monitor ends it as usual.

What follows from a new run:

- The ended run stays ended early. If an emergency exit ended it, that exit still counts toward the three.
- The new run is an ordinary run. If it finishes it earns the day, with the letter and stamp. It can be ended early again, and resumed again, as `<original>+2`.
- ``/Core/TripRunMachine/onStart(current:occurrenceID:)`` treats `<original>+n` as the original, so a catch-up start re-applies the block instead of beginning again.
- ``/Core/Travelers/forTrip(_:seed:)`` uses the original's ID, so the same traveler goes back out.

## Unlimited emergency exits for testing

Testing an emergency exit on a phone uses one of the month's three. Debug builds have a developer mode for that: Settings, For testing, **Unlimited emergency exits** (``/WYWO/AppModel/unlimitedEmergencyExits``). With it on, ``/Core/EmergencyExits/canUse(_:now:calendar:unlimited:)`` always allows one, and the Get back in screen says “unlimited in developer mode” instead of a count.

- Release builds, so TestFlight and the App Store, don't have the switch and ignore any saved value.
- Each exit is still logged as `.emergency`. Exits used this way count toward the month again once the switch is off.
- In the simulator, launch with `-unlimitedEmergencyExits YES` to turn it on without the switch.

## What can't be used as a way back in

A running trip can't be changed, switched off or deleted, and its tags and codes can't be paired or forgotten. Each would end the block without the trip's rule. ``/WYWO/AppModel`` refuses these and says why.
