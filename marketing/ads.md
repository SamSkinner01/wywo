# Launch copy

Words to go with the videos, posts and screenshots. They use the app's voice: short, plain, dry, and they never guilt anyone. The App Store text itself is in `app-store/listing.md`.

## Rules for anything written about the app

- Say only what version 1 does. No friends, no strangers' postcards, no widgets, no Android: those come later or not at all.
- No numbers we don't have. Don't claim it cuts screen time by some amount, or that it's "proven". We never see anyone's usage, so we can't know.
- No fact about a place that isn't in `handoff/data/places.json`. If a post names a place, use the app's own text for it.
- Never guilt or scare: no "you're addicted", no "your phone is stealing your life". The app is on the reader's side.
- "Free" is true and stays true: no ads, no in-app purchases, no subscription (decided 2026-12-23).
- Write "iPhone" and "App Store" exactly so. Use Apple's "Download on the App Store" badge only as Apple supplies it, unchanged, from the App Store Marketing Guidelines page. Our screenshots draw their own simple frame, not an Apple device image.
- The name in the App Store is "While You Were Out: Focus App" for now (see `docs/dev/Guides.docc/release.md`). In posts, "While You Were Out" alone is fine.

## One-liners

- Phone down. Someone goes out.
- Block apps. Get a letter back.
- Put the phone down. Walt has a shortcut.
- Your time back, a letter, and a stamp.
- An app blocker that writes to you.
- Back early? Take a walk to the front door.
- The streak survives a day off.

## Short description (about 50 words)

While You Were Out blocks the apps and websites you choose until you're back. While you're away, Penny, Walt or Dot goes somewhere real. When the trip ends you get your time back, a letter, a photo of the place, and a stamp for your passport. Free, no account, no ads.

## Longer description (about 150 words)

While You Were Out is an app blocker for iPhone that makes staying away feel like something. Choose the apps and websites to close and when you'll be back. While you're out, one of three travelers goes somewhere real: Penny, an earnest envelope who counts things; Walt, a pigeon whose shortcut always passes a bakery; or Dot, a snail in no hurry.

When the trip ends, you see the time you got back and read their letter. Turn it over for a photo of the real place and one fact about it, then press the day's stamp into your passport. Miss one day a week and the streak holds.

Getting back in early can take a walk: pair an NFC sticker or a QR code and leave it by the door. It's free, with no account and no ads, and nothing leaves your phone.

## Posts

Each goes with the image or video named. Hashtags are optional; if any, use two at most.

**`post-out.png`**
> Phone down. Walt goes out. Somewhere real, and he'll write when you're back.
> While You Were Out, free on iPhone.

**`post-letter.png`**
> Come back to a letter. This one's from Whitby: "Everyone else climbed the 199 steps. I flew up to the abbey." Then turn it over for the real place.

**`post-walk.png`**
> Want back in early? Pair an NFC sticker or a QR code and leave it by the front door. The walk is the point.

**`social.mp4`** (Reels, TikTok, Shorts)
> Block the apps. Walt goes out. You get a letter, a photo of the real place, and a stamp. Free, no account, no ads.

**`link.png`** is the preview image for the website, 1200 × 630. Put it in the page's `og:image`.

## Launch post (under 280 characters)

> While You Were Out is on the App Store. It blocks the apps you lose hours to, and while you're away, Penny, Walt or Dot goes somewhere real and writes to you. Free. No account, no ads, nothing leaves your phone.

## Search ads, if ever

Keyword groups that match the App Store keywords: app blocker, block apps, focus, screen time, digital detox, NFC lock. Don't bid on other apps' names.

## Where the files come from

Nothing generated is committed; it's all under `build/marketing/`. To make it again, with the iPhone 18 Pro simulator booted:

1. `marketing/screenshots/capture.sh`: builds the app and captures the screens.
2. `marketing/screenshots/render.sh`: App Store screenshots at 6.3" and 6.9", social posts and the link image.
3. `python3 marketing/video/make.py --record`: the App Preview and the social video.

The captures use DEBUG sample launches, so the place Walt visits is the place of the day they're made. Look at them before uploading: the post texts above quote Whitby.
