# Decisions

Where the app differs from the handoff's spec, the product owner decided it. Don't change these back because the spec says otherwise. Add new decisions here, with the date.

| Area | The spec said | The app does | Decided |
|---|---|---|---|
| Travelers | Choose one in setup. | Random each trip, seeded; nobody chooses. | 2026-12-23 |
| Goals | One goal. | Up to three, all optional. | 2026-12-23 |
| Notifications | Ask after the first finished trip. | Ask just before the first trip starts or is saved: the blocked screen's button needs them. | 2026-12-23, moved from setup 2026-12-29 |
| During a trip | Not specified. | Only the Out screen; the passport waits until the trip ends. | 2026-12-23 |
| Letters | Generated first, written as the fallback. | Written letters only in version 1; generation is built but switched off. | 2026-12-23 |
| Version 1 | Includes friends and strangers' postcards. | The solo app; friends and strangers come later. | 2026-12-23 |
| Passport | Not specified. | A month calendar. Days before the start day are faint, not missed. | 2026-12-23 |
| Go out | 20 minutes, 1 hour or 2 hours. | A “Back at” time; at least 20 minutes. | 2026-12-23 |
| 5-minute wait | Leaving the app cancels it (proposed). | Keeps counting when the user leaves; “Never mind, stay out” resets it; no notification when it's up. | 2026-12-23 |
| Tags and codes | Paired ones end any trip. | Any by default; a trip can choose which. | 2026-12-23 |
| Price | An open question; no paid plan. | Free. | 2026-12-23 |
| Ending early | Any early return ends the trip, with no stamp. | A regular trip can be resumed after it ends early, by its own way back in or an emergency exit, until its scheduled end, with at least 20 minutes left. If it then finishes, it earns the stamp. An emergency exit still counts. Trips started by hand can't be resumed. | 2026-12-24, widened from emergency exits only 2026-12-29 |
| Websites | Chosen with Apple's picker. | Also typed in by hand, as domains, up to 50 a trip. Apple's web filter blocks those, with Safari's own blocked page, and private browsing is off while the trip runs. | 2026-12-29 |
| Stamping | Press and hold after a trip; the traveler stamps at 12:01 if the user doesn't. | Same, but the return screen can be left with “Stamp later”, and the day stamped from its letter in the passport until midnight. Nothing about an unstamped trip holds up the next one. | 2026-12-29 |
| Coming back | Not specified when several trips end unseen. | One return screen: the latest, unless the day's first finished trip is also unseen, which comes back instead. While another trip runs, the Out screen comes first. | 2026-12-29 |
| Tags and codes | Not specified when none is paired. | A trip can't go out, be saved or be switched on with the tag or code rule until one of its kind is paired. The last one can't be forgotten while a trip that's on needs it. | 2026-12-29 |
| QR codes | Made by the app, to print. | Also any QR code the user already has, scanned to pair it. | 2026-12-29 |
| Setup | Goals, apps and when, then the travelers, before the passport. | No setup: the app opens on the passport and offers “Show me around”, a skippable tour that points at each part of it and ends with optional goals. It can be replayed from Settings. | 2026-12-29 |
| For testing | Not specified. | Only in debug builds and TestFlight uploads, never in App Store builds. App Review runs apps in the same sandbox as TestFlight, so the build submitted for review is a separate upload without it. | 2026-12-29 |
| Emergency exits in testing | Three a month. | Same, but debug builds have a developer mode with unlimited exits, under For testing. | 2026-12-29 |
| Name | Working title. | Home screen: While Out. App Store: “While You Were Out” is taken, so “While You Were Out: Focus App” for now; the final name waits on the trademark check. | 2026-12-23, App Store name 2026-12-29 |
| Icon | Not specified. | Walt on a postage stamp. | 2026-12-23 |
| Photos | Public domain, CC0 or CC BY. | Same, plus one approved CC BY-SA photo (Jambiani). | 2026-12-23 |

## Rules still marked proposed

The spec marks some rules as proposed. These stand until the product owner says otherwise:

- If two trips overlap, everything either one blocks stays blocked until its own trip ends.
- The day's first finished trip brings the place, so it never changes once seen.
- “Stamp for me” off leaves unstamped days earned but blank; they still count for the streak.
- Rest days work by calendar week, starting on the user's first weekday.
