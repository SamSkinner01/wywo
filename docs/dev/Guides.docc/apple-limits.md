# Apple's limits

Screen Time's APIs are strict, and these limits explain much of the code's shape. When an API is unclear, read Apple's current documentation rather than relying on memory.

| Limit | Value | What the app does |
|---|---|---|
| Monitored activities, app and extensions together | 20 | One activity per trip, never one per weekday. Up to 19 regular trips on, leaving one slot for Go out (``/WYWO/Schedules/maximumActivities``). |
| Apps, and websites, one store can shield | 50 each | Checked when saving; more needs a whole category (``/WYWO/Shielding/maximumTokens``). |
| Websites typed in, on the web filter | 50 domains | The Websites sheet stops at 50 (``/Core/Websites/maximum``). |
| Apple's picker and websites | Lists only websites Safari has reported, with no way to type one in | Typed websites go to `webContent.blockedByFilter = .specific(…)` instead, by domain. |
| The web filter | Any policy but `.none` turns off Safari private browsing; blocked sites get Safari's own page, not our shield | Set only while a trip with typed websites runs, and cleared with the store. Not yet checked on a device, nor how two stores' filters combine. |
| Shortest monitored interval | 15 minutes | The product's shortest trip is 20 minutes (``/Core/RegularSchedule/minimumMinutes``). |
| Longest monitored interval | A week | Regular trips repeat daily; hand-started trips end within a day. |
| Blocked screen | An icon, colors, short text, two buttons | The full illustration is in the app's Out screen. |
| Blocked screen buttons, iOS 26 and later | Capsules as narrow as the first label, about 75 points of text | Labels as short as “Stay out” and “Back in”. A longer one wraps onto two lines. |

## Things that can't be done

- **Read the chosen apps' names.** They're opaque tokens. The app never needs them.
- **Use usage data.** Data from DeviceActivityReport can't leave its extension, so no feature may depend on it. The app only knows about its own trips.
- **Open the app from the blocked screen before iOS 26.5.** Post a local notification instead. Never use private APIs; apps have been rejected for it.
- **Block calls or emergency features.** iOS never shields them.

## Entitlements

Family Controls is needed by the app and by every extension that uses it. Development signing works with a paid team; distribution needs Apple's approval of the entitlement. NFC tag reading is needed by the app only.

## Extensions

Extensions have little memory and may be killed at any time. Keep them to a few small file reads and writes, and put logic in Core or Shared so the app's catch-up can do the same thing.
