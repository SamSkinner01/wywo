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

- **Build numbers.** The build number is the commit count on `HEAD`, so a TestFlight build maps to a commit. The version is `MARKETING_VERSION` in `Config/Base.xcconfig`. The script refuses a tree with uncommitted changes.
- **Signing.** It uses the team in `Config/Local.xcconfig` and the bundle IDs in `Config/Base.xcconfig` (`app.whileyouwereout` and its three extensions), the same as `scripts/run-on-phone.sh`, with automatic signing. Distribution signing needs the Family Controls distribution entitlement. Apple assigned it to the team on 2026-12-29, and automatic signing then included it for the app and all three extensions, with nothing to switch on per App ID.
- **Before the first upload.** Create the app in App Store Connect with the main bundle ID. The bundle ID can't change once a build is uploaded to that record.
- **Export compliance.** `ITSAppUsesNonExemptEncryption` is `NO` in the app's Info.plist: the app's only cryptography is hashing tag and code tokens, and it sends nothing anywhere. App Store Connect then skips the export compliance questions.
- **Privacy manifest.** `App/PrivacyInfo.xcprivacy` declares no tracking and no collected data, and the one API Apple asks a reason for: `UserDefaults`, reason `CA92.1`, data only the app itself reads. App Store Connect refuses uploads that use such an API without a reason. Only the app uses `UserDefaults`; the extensions use none of those APIs. If code starts using one (file timestamps, system uptime, disk space, user defaults), add the reason, and give an extension its own manifest if it's the one using it.
- **Internal testers** (people on the team in App Store Connect) can install a build once it's processed, with no review. External testers need Beta App Review and the test information App Store Connect asks for.

## Before submitting

- **Family Controls distribution.** Apple must approve the entitlement for distribution, for the app and every extension that uses it. Request it well ahead.
- **TestFlight.** Test blocking, the monitor, the shields, NFC and notifications on real iPhones through a TestFlight build. The simulator and tests can't prove them.
- **Privacy.** The App Store needs a privacy policy URL. The app collects nothing: no account, no server, no analytics.
- **Content.** Every ready place needs a checked fact, a photo with its credit, and three letters. See [Add or change a place](<doc:places>).
- **Strings.** Run `scripts/sync-strings.sh` after the final build and commit the catalogs.
- **Docs.** Run `scripts/build-docs.sh` and fix anything it reports, and update the user guide's screenshots if screens changed.
