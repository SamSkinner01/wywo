# Ship a release

Version 1 is the solo app: no friends' letters or strangers' postcards yet. The full checklist and open decisions are in `docs/plans/v1.md`.

## Names and icon

| What | Where |
|---|---|
| App Store name | “While You Were Out: Focus App” for now, set in App Store Connect. “While You Were Out” is taken. It can change until a version is submitted for release. |
| Name under the icon | `APP_DISPLAY_NAME` in `Config/Base.xcconfig`: “While Out”. It's also used in Screen Time's permission prompt and in notifications. |
| Icon | `App/Assets.xcassets/AppIcon.appiconset`, made from `docs/icon/AppIcon.svg`. See `docs/icon/README.md`. |

## TestFlight

`scripts/testflight.sh` archives a Release build and uploads it to App Store Connect. `scripts/testflight.sh --check` signs it for the App Store without uploading, which shows whether signing works first.

- **Two kinds of build.** A plain run uploads a build for TestFlight, compiled with `TESTFLIGHT`, so Settings offers For testing. `--for-review` uploads the build to submit, without it: App Review runs apps in StoreKit's sandbox, as TestFlight does, so a sandbox check alone would show For testing to the reviewer (supervisor, 2026-12-29). Both appear under TestFlight in App Store Connect; submit only a build whose number ends in `.1`.
- **Build numbers.** The build number is the commit count on `HEAD`, such as 90, so a build maps to a commit; a `--for-review` build adds `.1`, such as 90.1. App Store Connect takes only numbers higher than the last build uploaded for the version, so upload a commit's TestFlight build before its review build. The version is `MARKETING_VERSION` in `Config/Base.xcconfig`. The script refuses a tree with uncommitted changes.
- **Signing.** It uses the team in `Config/Local.xcconfig` and the bundle IDs in `Config/Base.xcconfig` (`app.whileyouwereout` and its three extensions), the same as `scripts/run-on-phone.sh`, with automatic signing. Distribution signing needs the Family Controls distribution entitlement. Apple assigned it to the team on 2026-12-29, and automatic signing then included it for the app and all three extensions, with nothing to switch on per App ID.
- **Before the first upload.** Create the app in App Store Connect with the main bundle ID. The bundle ID can't change once a build is uploaded to that record.
- **Export compliance.** `ITSAppUsesNonExemptEncryption` is `NO` in the app's Info.plist: the app's only cryptography is hashing tag and code tokens, and it sends nothing anywhere. App Store Connect then skips the export compliance questions.
- **Privacy manifest.** `App/PrivacyInfo.xcprivacy` declares no tracking and no collected data, and the one API Apple asks a reason for: `UserDefaults`, reason `CA92.1`, data only the app itself reads. App Store Connect refuses uploads that use such an API without a reason. Only the app uses `UserDefaults`; the extensions use none of those APIs. If code starts using one (file timestamps, system uptime, disk space, user defaults), add the reason, and give an extension its own manifest if it's the one using it.
- **Internal testers** (people on the team in App Store Connect) can install a build once it's processed, with no review. External testers need Beta App Review and the test information App Store Connect asks for.

## App Store page

Everything for the product page is in `marketing/`. `marketing/ads.md` has the launch copy and the rules for writing about the app.

| What | Where |
|---|---|
| Name, subtitle, description, keywords and the other fields | `marketing/app-store/listing.md`. `python3 marketing/app-store/check-listing.py` checks them against Apple's limits. |
| Notes for App Review | `marketing/app-store/review-notes.md`, and `review-qr.png` to attach. |
| Website | `docs/site/user/`: the product page, the user guide, `privacy.html` and `support.html`. `.github/workflows/pages.yml` publishes it to GitHub Pages at https://whileyouwereout.app/ whenever it changes on `main`. |
| Screenshots | `marketing/screenshots/capture.sh` captures the screens in the simulator, then `render.sh` frames them at 1206 × 2622 (6.3") and 1320 × 2868 (6.9") with their captions from `shots.html`. |
| App Preview and social video | `python3 marketing/video/make.py --record`: a 24-second preview at 886 × 1920, about 11 Mbps with a silent stereo track, and a 1080 × 1920 cut with captions. |
| Social posts and link image | `render.sh` again: three 1080 × 1350 posts and a 1200 × 630 link preview, from `marketing/social/posts.html`. |
| Product page header and search results image | `render.sh` too: Apple's optional creative assets, 3840 × 1646 and 3840 × 2560, from `marketing/creative/creative.html`, with the travelers inside Apple's art safe areas. Upload them in App Store Connect's Asset Library, which reviews them on their own; the app's submission doesn't need them. |
| Search results video | `python3 marketing/creative/video.py`: the same scene moving, a 6-second seamless loop at 2880 × 1920, for the search results slot in place of the still. Add `header` for a header video too. |

The pictures come from the debug sample launches (see [See any screen](<doc:sample-screens>)), with seed 5 so Walt goes out and writes back. Where he goes is the place of the day they're made, so check the captures before uploading. Everything made goes to `build/marketing/`, which git ignores.

## Before submitting

- **Family Controls distribution.** Apple must approve the entitlement for distribution, for the app and every extension that uses it. Request it well ahead.
- **TestFlight.** Test blocking, the monitor, the shields, NFC and notifications on real iPhones through a TestFlight build. The simulator and tests can't prove them.
- **Privacy and support.** The App Store needs a privacy policy URL and a support URL with contact details: `privacy.html` and `support.html` on the website, which give support@whileyouwereout.app. The app collects nothing: no account, no server, no analytics.
- **Content.** Every ready place needs a checked fact, a photo with its credit, and three letters. See [Add or change a place](<doc:places>).
- **Strings.** Run `scripts/sync-strings.sh` after the final build and commit the catalogs.
- **Docs.** Run `scripts/build-docs.sh` and fix anything it reports, and update the user guide's screenshots if screens changed.
