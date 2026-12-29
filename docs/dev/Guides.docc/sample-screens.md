# See any screen

Trips can't really run in the simulator, so debug builds read launch arguments that fill the app with made-up trips and open a chosen screen. ``/WYWO/SampleData`` does it; release builds ignore all of these.

> Important: `-sample` erases the app's shared files before writing the sample. Use it in the simulator, never on a phone with real trips.

## Launching

Build for the simulator with ad-hoc signing (see [Set up your Mac](<doc:setup>)), install, then launch with arguments. Stop the app first: launching an app that's already running ignores new arguments.

```sh
xcrun simctl terminate booted <bundle id>
xcrun simctl launch booted <bundle id> -sample back -sampleRule waitFiveMinutes
```

In Xcode, add the same arguments under the scheme's Run options, Arguments Passed On Launch.

## Arguments

| Argument | Opens |
|---|---|
| `-sample passport` | The passport with twelve days out and a rest day. Also `new` for a first launch with “Show me around” offered, and `return`, `later`, `early`, `traveler`, `out` and `back`; `exit` and `exitHome` for an emergency exit that can be resumed, on its letter or on the passport; `nextOut` for a trip running while an earlier one today is unseen and unstamped; and `waiting` for today's trip left with “Stamp later”. |
| `-sampleRoute goOut` | A pushed screen over the passport: `settings`, `trips`, `trip`, `newTrip`, `tags`, `who`, `goal`, `credits`, `goOut`, `testing` or `letters`. |
| `-sampleRule waitFiveMinutes` | The way back in for `out` and `back`: `justTap`, `waitFiveMinutes`, `nfcTag` or `qrCode`. |
| `-sampleKeys YES` | Pairs pretend tags (Desk, Front door) and codes (Fridge, Car); sample trips choose Desk. |
| `-samplePage postcard` | The return screen turned over to the postcard, or `stamp` for the stamp page, or `websites` to open the Websites sheet on a screen that has one. These play by themselves, to record: `flip` turns the letter over and back, `stamped` presses the stamp, and `demo` does both and goes on to the passport. |
| `-sampleWebsites YES` | Gives “Go out” three typed websites. Without it, “Go out” has none. |
| `-sampleScroll bottom` | Opens every page scrolled to its end, to see what's below the fold. A number from 0 to 1, such as `0.6`, opens it that far down. |
| `-manualUnlockRule nfcTag` | The way back in “Go out” starts on. Any saved setting can be set this way for one launch. |
| `-sampleTour 3` | “Show me around” at that step, counting from 1, or `offer` or `goals` for its first and last cards. |
| `-sampleMonthBack 1` | The passport on last month. |
| `-sampleOpenDay 2` | The letter from two days ago, open over the passport. |
| `-samplePlace bled` | Sends the latest day to that place, to see its letter and postcard. |
| `-sampleSeed 7` | Another seed, so other travelers go out. The same seed always sends the same travelers and gives the return screen the same color; the places still follow the day. |

## Screenshots

For clean screenshots, set the status bar first:

```sh
xcrun simctl status_bar booted override --time 9:41 --batteryLevel 100 --batteryState charged
xcrun simctl io booted screenshot passport.png
```

The App Store screenshots, the App Preview and the social posts are made this way by the scripts in `marketing/`. See [Ship a release](<doc:release>).

## Adding a route

When you add a screen, add a case to ``/WYWO/SampleData/route`` so others can open it, and list it here.
