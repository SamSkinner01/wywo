# App Store listing, version 1.0

Draft text for App Store Connect, English (U.S.). Each field's text is in the block under its heading, ready to paste. `python3 marketing/app-store/check-listing.py` checks every block against Apple's limits.

Fields marked **Needs the supervisor** can't be filled in from the repo.

## Name

Up to 30 characters. "While You Were Out" is taken in App Store Connect; this is the name in use until the trademark check settles the final one.

```text
While You Were Out: Focus App
```

## Subtitle

Up to 30 characters. Shown under the name. Two alternatives follow the first.

```text
App blocker that sends letters
```

Alternatives: "Block apps. Get a letter back." and "Phone down. Someone goes out."

## Promotional text

Up to 170 characters. Can change any time without a new version.

```text
Free, every feature. No account, no ads, and nothing leaves your phone. Put it down for a while, and Penny, Walt or Dot goes somewhere real and writes to you.
```

## Description

Up to 4,000 characters, plain text.

```text
Put your phone down. Penny, Walt or Dot goes somewhere real while you're out, and writes to you.

While You Were Out closes the apps and websites you choose until you're back. When the trip ends, you see how much time you got back and read a letter from wherever your traveler went. Turn it over for a photo of the real place and one true fact about it. Then press the day's stamp into your passport.

HOW IT WORKS
• Go out: pick apps and websites, and when you'll be back.
• Regular trips: work hours, bedtime, Sunday mornings. They start and end on their own, even past midnight.
• Your chosen apps show a blocked screen until the trip ends.
• Come back to your time back, a letter and a stamp.

GETTING BACK IN CAN TAKE A WALK
Each trip has its own way back in: one tap, a five-minute wait, an NFC tag or a QR code. Pair any cheap NFC sticker, print a QR code, or use one you already have, and keep it by the front door or in the car. Three emergency exits a month end any trip, and a regular trip you leave early can be picked back up.

A PASSPORT THAT DOESN'T NAG
• The day's first finished trip earns a stamp, and you press it yourself.
• Miss one day a week and keep your streak.
• Ended a trip early? The time still counts.
• Forgot to stamp? The traveler does it at 12:01 AM, a bit crooked.
• Tap any stamp to read that day's letter again.

THREE TRAVELERS
Penny, a small envelope with legs. Earnest. Counts things.
Walt, a pigeon. Knows a shortcut, and it always goes past a bakery.
Dot, a snail. Slow and content.
Nobody chooses. You find out who when you go.

PRIVATE, BECAUSE THERE'S NO SERVER
No account, no ads, no tracking. Your trips, stamps and goals stay on your phone, and everything works offline. Apple gives the app sealed tokens, not app names, so it never knows which apps you chose, and it never reads your screen time.

FREE
Every feature, for everyone. No subscription.

Needs iOS 18 or later, and your permission to use Screen Time, which is how it closes apps.
```

Two lines are left out until they're checked: "Works with VoiceOver, larger text and Reduce Motion." waits for the accessibility pass (`docs/plans/v1.md`), and "Calls and emergency features never close." for a check on the phone with every category closed.

## Keywords

Up to 100 bytes, separated by commas. Words already in the name aren't repeated, and no other app's name is used.

```text
blocker,block apps,app limit,detox,distraction,unplug,nfc,qr code,timer,postcard,travel,stamp,habit
```

## What's New in This Version

```text
The first version. Go out, come back, get a letter.
```

## Categories

Primary: **Productivity**. Secondary: **Lifestyle**.

## Price

Free. No in-app purchases (supervisor, 2026-12-23).

## Age rating

**Needs the supervisor.** Version 1 has no user-generated content, chat, web browsing, ads, purchases, gambling, violence or mature themes, so every answer in Apple's questionnaire should be "None" or "No", which normally gives the lowest rating. The v1 plan still lists a proposed "ages 13 and up" rule; that is about who the app is for, not this questionnaire, and is yours to settle.

## App Privacy

Answer **"No, we do not collect data from this app."** That gives the label "Data Not Collected". It's true of version 1: no account, no server, no analytics, no third-party code. Crash reports that people choose to share with developers through Apple don't count as collection by the app.

## URLs

| Field | Value |
|---|---|
| Privacy Policy URL | `https://whileyouwereout.app/privacy.html` (source: `docs/site/user/privacy.html`). Required. |
| Support URL | `https://whileyouwereout.app/support.html`, which gives support@whileyouwereout.app as the contact. Apple requires real contact details there. |
| Marketing URL | `https://whileyouwereout.app/`, the product page. Optional. |

## Copyright

**Needs the supervisor:** the year and the owner's name, as it should appear publicly, such as "2027 Your Name".

## App Review

The notes for the reviewer are in `review-notes.md`. No sign-in is needed, so leave the demo account empty.
