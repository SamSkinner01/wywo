# Guides

Set up your Mac, learn how the app works, and make common changes safely.

@Metadata {
    @TechnologyRoot
}

## Overview

While You Were Out is an iPhone app that closes distracting apps and websites for a while and makes staying away feel rewarding. While the user is off their phone, a small character (Penny, Walt or Dot) goes somewhere real. When the user comes back they get their time back, a letter and a passport stamp.

These docs are for engineers working on the app. If you're new, read <doc:setup>, then <doc:first-change>, then <doc:architecture>. If you know iOS well and want the mechanics, start with <doc:trip-log> and <doc:trip-lifecycle>.

### What's in the box

- **An app and three extensions.** The app has every screen. A monitor extension starts and ends trips on schedule, and two shield extensions draw the blocked screen and handle its buttons. See <doc:architecture>.
- **A pure Swift package, Core.** Every rule about days, streaks, stamps, places and letters, with Swift Testing tests. It never reads the clock itself. See the ``/Core`` reference.
- **One shared folder.** The four processes talk through small JSON files in an App Group container. See <doc:files>.
- **No server and no account.** Everything runs on the phone, offline.

### How these docs are organized

| Part | What you'll find |
|---|---|
| Guides | This part: setting up, how the app works, step-by-step recipes and the product decisions. |
| ``/Core`` | Every public type and member of the Core package, from its doc comments. |
| ``/WYWO`` | The app module: the app target plus the code in `Shared/` that it compiles in, including internal declarations. |

Code names in these pages link to their reference page, like ``/WYWO/TripEngine`` or ``/Core/DayKey``. The site is built with Swift-DocC by `scripts/build-docs.sh`, so the reference is only as good as the doc comments. See <doc:writing-docs>.

### Stack

Swift 6 with strict concurrency, SwiftUI and Swift Testing. FamilyControls, ManagedSettings and DeviceActivity for blocking. Core NFC and VisionKit for tags and QR codes. FoundationModels for optional letter writing (switched off in version 1). Minimum iOS 18. No third-party packages.

## Topics

### Essentials

- <doc:setup>
- <doc:first-change>
- <doc:layout>

### How it works

- <doc:architecture>
- <doc:trip-log>
- <doc:trip-lifecycle>
- <doc:getting-back-in>
- <doc:product-rules>
- <doc:files>
- <doc:app-layer>
- <doc:apple-limits>

### Common tasks

- <doc:sample-screens>
- <doc:screens>
- <doc:strings>
- <doc:places>
- <doc:core-rules>
- <doc:saved-data>
- <doc:extensions>

### Project

- <doc:testing>
- <doc:writing-docs>
- <doc:release>
- <doc:decisions>
- <doc:glossary>
