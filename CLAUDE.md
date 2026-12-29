# While You Were Out: repo guide

@handoff/CLAUDE.md

The product handoff (spec, build plan, designs, places) lives in `handoff/`, unpacked from `wywo-handoff.zip`. It isn't committed. Paths in the handoff's own CLAUDE.md, such as `docs/SPEC.md`, are relative to `handoff/`. Milestone plans for this repo are in `docs/plans/`.

## Layout

| Folder | What's in it |
|---|---|
| `Core/` | Swift package: pure logic and its Swift Testing tests |
| `Shared/` | Code built into the app and all three extensions: App Group files, trip settings, the trip engine, shielding, schedules |
| `App/` | The app target |
| `Monitor/`, `ShieldConfig/`, `ShieldAction/` | The three extensions |
| `Support/` | Info.plists and entitlements, one folder per target |
| `Config/Base.xcconfig` | Display name, the app's bundle ID prefix (`app.whileyouwereout`) and App Group, version. The team goes in `Config/Local.xcconfig` (ignored by git) |
| `scripts/` | `sync-strings.sh` fills the String Catalogs from a build |
| `marketing/` | App Store text, review notes and the review QR code, launch copy, and the scripts that make screenshots, videos and posts into `build/marketing/` |

`WYWO.xcodeproj` uses folder-synchronized groups: a file added under one of the folders above joins its target automatically. `Shared/` belongs to all four targets, so code there must be extension-safe and must not contain user-facing strings (each target has its own catalog).

## Commands

- Core tests on the Mac: `cd Core && swift test`
- Core tests on an iOS simulator: `cd Core && xcodebuild test -scheme Core -destination 'platform=iOS Simulator,name=iPhone 18 Pro'`
- Build everything: `xcodebuild -project WYWO.xcodeproj -scheme WYWO -destination 'generic/platform=iOS Simulator' -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build`
- After adding or changing user-facing text: build, then `scripts/sync-strings.sh build/dd`, and commit the catalogs.
- Before pushing: `scripts/ci.sh` (what the Forgejo workflow runs on the `mac-studio-host` runner).
- Developer docs are Swift-DocC: guides in `docs/dev/Guides.docc`, API reference from `///` comments, grouped by `Core/Sources/Core/Core.docc` and `App/WYWO.docc`. `scripts/build-docs.sh --serve` builds and serves them; warnings are errors. Put a new type in a topic on its module's landing page. Nothing generated is committed.
- User guide: `docs/site/user/`.
- To put the app on the connected iPhone: `scripts/run-on-phone.sh`. It needs a paid Apple Developer Program team in Xcode: a free Personal Team can't sign Family Controls or NFC.
- To run in the simulator with the App Group working, build with `CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual` instead of `CODE_SIGNING_ALLOWED=NO`. Blocking, the monitor and NFC still only work on a real iPhone.
