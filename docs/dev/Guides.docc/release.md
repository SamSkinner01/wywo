# Ship a release

Version 1 is the solo app: no friends' letters or strangers' postcards yet. The full checklist and open decisions are in `docs/plans/v1.md`.

## Names and icon

| What | Where |
|---|---|
| App Store name | “While You Were Out”, set in App Store Connect. |
| Name under the icon | `APP_DISPLAY_NAME` in `Config/Base.xcconfig`: “While Out”. It's also used in Screen Time's permission prompt and in notifications. |
| Icon | `App/Assets.xcassets/AppIcon.appiconset`, made from `docs/icon/AppIcon.svg`. See `docs/icon/README.md`. |

## Before submitting

- **Family Controls distribution.** Apple must approve the entitlement for distribution, for the app and every extension that uses it. Request it well ahead.
- **TestFlight.** Test blocking, the monitor, the shields, NFC and notifications on real iPhones through a TestFlight build. The simulator and tests can't prove them.
- **Privacy.** The App Store needs a privacy policy URL. The app collects nothing: no account, no server, no analytics.
- **Content.** Every ready place needs a checked fact, a photo with its credit, and three letters. See [Add or change a place](<doc:places>).
- **Strings.** Run `scripts/sync-strings.sh` after the final build and commit the catalogs.
- **Docs.** Run `scripts/build-docs.sh` and fix anything it reports, and update the user guide's screenshots if screens changed.
