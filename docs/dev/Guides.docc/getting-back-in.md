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
- A QR code reads `wywo-unlock:` (``/Core/UnlockSecret/qrPrefix``) followed by the token in URL-safe base64 without padding.
- A trip's ``/WYWO/TripConfig/unlockKeys`` lists the hashes that end it. `nil` means any paired key of its kind.
- ``/Core/UnlockSecret/verdict(for:paired:chosen:)`` answers accepted, not for this trip, or not paired, so the app can say which. If none of a trip's chosen keys is still paired, ``/Core/UnlockSecret/accepted(paired:chosen:)`` falls back to all paired keys, so forgetting a tag never strands a trip.

## Ending the run

``/WYWO/TripEngine/endEarly(tripID:kind:method:now:timeZone:)`` clears the trip's store, appends an `endedEarly` event with the ``/Core/EndMethod``, and closes the run state. The trip's time still counts toward time back, but it earns no stamp.

## What can't be used as a way back in

A running trip can't be changed, switched off or deleted, and its tags and codes can't be paired or forgotten. Each would end the block without the trip's rule. ``/WYWO/AppModel`` refuses these and says why.
