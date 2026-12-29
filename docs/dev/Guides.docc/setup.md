# Set up your Mac

Get the project building, the tests passing and the app on screen. Allow about fifteen minutes.

## What you need

- A Mac with Xcode 27 or later and an iPhone simulator. The project is built with Xcode 27.2 and Swift 6.4.
- For a real iPhone: membership of a paid Apple Developer Program team. A free Personal Team can't sign Family Controls or NFC, so the app won't install.

> Note: Blocking, the monitor extension, the blocked screen and NFC only work on a real iPhone. The simulator can show every screen with sample data, but no trip really runs there.

## Run the tests

Core's tests run on the Mac in under a second:

```sh
cd Core && swift test
```

Before pushing, run what CI runs: Core on the Mac and on an iOS simulator, a build of the app and its extensions, and the documentation site.

```sh
scripts/ci.sh
```

## Build everything

```sh
xcodebuild -project WYWO.xcodeproj -scheme WYWO \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build
```

Or open `WYWO.xcodeproj` in Xcode and build the WYWO scheme.

## Run in the simulator

An unsigned build can't reach its App Group, and the app then says “Something's missing”. Sign it ad hoc instead:

```sh
xcodebuild -project WYWO.xcodeproj -scheme WYWO \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath build/sim \
  CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual build
xcrun simctl install booted build/sim/Build/Products/Debug-iphonesimulator/WYWO.app
xcrun simctl launch booted <bundle id> -sample passport
```

The `-sample` argument fills the app with made-up trips so you can see any screen. See [See any screen](<doc:sample-screens>).

## Run on your iPhone

1. Pair the iPhone with your Mac, unlock it, and turn on Developer Mode in its Settings.
2. Sign in to Xcode with an account on a paid team.
3. Run:

```sh
scripts/run-on-phone.sh
```

The first run writes `Config/Local.xcconfig`, which git ignores, with your team from Xcode's accounts. The bundle IDs are the app's real ones, `app.whileyouwereout` and that plus `.monitor`, `.shieldconfig` and `.shieldaction`, from `BUNDLE_ID_PREFIX` in `Config/Base.xcconfig`. The App Group, `group.app.whileyouwereout`, follows from it too.

They're registered to the team that ships the app. If you're on another team, add your own `BUNDLE_ID_PREFIX = com.yourname.wywo` to `Local.xcconfig` and delete its first line, which tells the script it may rewrite the file.

> Important: Change the bundle IDs and App Group only in an xcconfig file, never with command-line overrides. Otherwise the app and its extensions can end up in different groups and stop seeing each other's files.

## Next

Make [your first change](<doc:first-change>).
