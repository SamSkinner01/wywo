# Notes for App Review

Paste the block below into App Store Connect → App Review Information → Notes, and attach `review-qr.png` (in this folder) under Attachment. No sign-in is needed.

```text
While You Were Out closes apps and websites the user chooses, for as long as the user chooses, using the Screen Time API (FamilyControls with individual authorization, ManagedSettings, DeviceActivity). It is for people limiting their own phone use, not parental control. There is no account and no server: nothing leaves the device.

To try a trip:
1. Open the app. It opens on the passport (a calendar). "Show me around" is optional; tap Skip if you like.
2. Tap Go out, then Choose. Allow Screen Time access when iOS asks, and pick an app, for example News.
3. Set "Back at" to 20 minutes or more from now, keep "Just tap" as the way back in, and tap Go out. Allow notifications when asked.
4. Open the app you picked: iOS shows its blocked screen. "Back in" opens our app on iOS 26.5 and later (ShieldActionResponse.openParentalControlsApp); on earlier versions it sends a notification that opens it.
5. In our app, "Call [traveler] home early", then "Get back in now", ends the trip at once with "Just tap".

To see the letter and the stamp, let a trip run to its "Back at" time (at least 20 minutes). Our app can be closed meanwhile. When it ends, the app shows how long it lasted, a letter from a real place, and a stamp to press and hold. A trip ended early shows the time but earns no stamp, unless it was a regular trip that is picked back up.

Other ways back in can be tested too:
- QR code: the attached QR code works. Settings → Tags and codes → "Scan one you have" pairs it (or any QR code; "Make a QR code" shows one to print). Then choose "Scan a QR code" when going out, and scan it to get back in.
- NFC: needs an NFC sticker; "Pair a tag" writes a random code to it.
- "Emergency exit" ends any trip, three times a month.

Regular trips (the calendar icon on the passport) start and end on a schedule through a DeviceActivity monitor extension. The shortest trip is 20 minutes.

The letters are written by us. Each place's photo is credited on the postcard (Wikimedia Commons), and its fact comes from Wikidata or Wikipedia; credits are in Settings → Credits.
```
