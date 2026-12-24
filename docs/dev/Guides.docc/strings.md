# Add user-facing text

Every word the user sees comes from a String Catalog. Each target has its own: `App/`, `Monitor/`, `ShieldConfig/` and `ShieldAction/` each hold a `Localizable.xcstrings`.

## Steps

1. Write the text in code as a `LocalizedStringKey` (`Text("Go out")`) or with `String(localized:)`. Interpolate values rather than joining strings, so translators see whole sentences:

```swift
Text("This trip ends at \(end).")
String(localized: "Tap to open \(AppInfo.displayName).")
```

2. Build, then fill the catalogs from the build's string data:

```sh
xcodebuild -project WYWO.xcodeproj -scheme WYWO \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build
scripts/sync-strings.sh build/dd
```

3. Commit the changed catalogs with the code.

Xcode syncs catalogs itself when you build in the IDE; the script does the same from the command line.

## No text in Shared

Code in `Shared/` is compiled into all four targets, but each target has its own catalog. So Shared code takes its words as parameters from the target that calls it. ``/WYWO/MorningNotices/schedule(for:files:now:calendar:title:body:)`` is the pattern: the monitor passes `MorningNoticeText`'s words, and the app passes the traveler's own.

## Plurals

Use automatic grammar agreement:

```swift
Text("^[\(count) tag](inflect: true) paired.")
```

## Voice

Short, plain, dry. Penny is earnest and counts things. Walt always passes a bakery. Dot is slow and content. Never guilt the user, and never add a fact about a place that isn't in the data.

## The app's name

The name under the icon is `APP_DISPLAY_NAME` in `Config/Base.xcconfig`, “While Out”. Use ``/WYWO/AppInfo/displayName`` in text instead of writing the name.
