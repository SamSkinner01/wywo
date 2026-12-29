# Project layout

Where the code lives, and the rules for each folder.

| Folder | What's in it | Rules |
|---|---|---|
| `Core/` | Swift package: every rule about days, trips, stamps, places and letters, with its tests. | No UI, no Screen Time imports, never `Date()`: callers pass the clock, calendar and time zone. |
| `Shared/` | Built into the app and all three extensions: shared files, trip settings, the trip engine, shields, schedules. | Must be extension-safe. No user-facing strings: each target has its own String Catalog. |
| `App/` | The app: the model, screens, design system, places and photos. | All UI lives here. |
| `Monitor/`, `ShieldConfig/`, `ShieldAction/` | The three extensions, one file each. | Tiny: read a little, append an event, leave the rest to the app. |
| `Support/` | Info.plist and entitlements, one folder per target. | Family Controls on all four; NFC on the app. |
| `Config/` | `Base.xcconfig`: display name, the app's bundle ID prefix and App Group, version. | Your team goes in `Local.xcconfig`, which git ignores. |
| `scripts/` | Strings sync, phone install, CI, docs. | |
| `docs/` | Milestone plans, the release plan, the icon source, the user guide, and these guides in `docs/dev/Guides.docc`. | |
| `marketing/` | The App Store text, the reviewer's notes, the privacy policy draft, launch copy, and the scripts that make screenshots, videos and posts. | Commit sources only: what they make goes to `build/marketing/`. |

## How files join targets

`WYWO.xcodeproj` uses folder-synchronized groups. A file added under one of the folders above joins its target automatically, with no project edit. `Shared/` belongs to all four targets, so anything in it is compiled four times and must work inside an extension.

## Inside the app

| Path | What's there |
|---|---|
| `App/AppModel.swift` | ``/WYWO/AppModel``: the app's state and every action. |
| `App/Journey.swift` | ``/WYWO/Journey``: earned days, stamps, visits and the screen to show after a trip. |
| `App/Screens/` | One file per area: passport and Go out, Show me around, trips, out, return, settings, goals and travelers. |
| `App/Design/` | Colors, fonts, shared views and the vector drawings. |
| `App/Places/places.json` | The places, their facts, photo credits and letters. |
| `App/SampleData.swift` | Debug-only sample data and launch routes. |

## The handoff

The product handoff (spec, build plan, screen designs) lives in `handoff/`, unpacked from a zip and not committed. Where the spec and the designs disagree, the spec wins. Where the spec is silent or contradicts itself, ask the product owner rather than invent a rule. Decisions that changed the spec are listed in [Decisions](<doc:decisions>).
