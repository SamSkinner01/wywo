# Decisions

Where the app differs from the handoff's spec, the product owner decided it. Don't change these back because the spec says otherwise. Add new decisions here, with the date.

| Area | The spec said | The app does | Decided |
|---|---|---|---|
| Travelers | Choose one in setup. | Random each trip, seeded; nobody chooses. | 2026-12-23 |
| Goals | One goal. | Up to three, all optional. | 2026-12-23 |
| Notifications | Ask after the first finished trip. | Ask at setup. | 2026-12-23 |
| During a trip | Not specified. | Only the Out screen; the passport waits until the trip ends. | 2026-12-23 |
| Letters | Generated first, written as the fallback. | Written letters only in version 1; generation is built but switched off. | 2026-12-23 |
| Version 1 | Includes friends and strangers' postcards. | The solo app; friends and strangers come later. | 2026-12-23 |
| Passport | Not specified. | A month calendar. Days before the start day are faint, not missed. | 2026-12-23 |
| Go out | 20 minutes, 1 hour or 2 hours. | A “Back at” time; at least 20 minutes. | 2026-12-23 |
| 5-minute wait | Leaving the app cancels it (proposed). | Keeps counting when the user leaves; “Never mind, stay out” resets it; no notification when it's up. | 2026-12-23 |
| Tags and codes | Paired ones end any trip. | Any by default; a trip can choose which. | 2026-12-23 |
| Price | An open question; no paid plan. | Free. | 2026-12-23 |
| Emergency exit | Any early return ends the trip, with no stamp. | A regular trip can be resumed after an emergency exit, until its scheduled end, with at least 20 minutes left. If it then finishes, it earns the stamp. The exit still counts. Trips started by hand can't be resumed. | 2026-12-24 |
| Name | Working title. | App Store: While You Were Out. Home screen: While Out. | 2026-12-23 |
| Icon | Not specified. | Walt on a postage stamp. | 2026-12-23 |
| Photos | Public domain, CC0 or CC BY. | Same, plus one approved CC BY-SA photo (Jambiani). | 2026-12-23 |

## Rules still marked proposed

The spec marks some rules as proposed. These stand until the product owner says otherwise:

- If two trips overlap, everything either one blocks stays blocked until its own trip ends.
- The day's first finished trip brings the place, so it never changes once seen.
- “Stamp for me” off leaves unstamped days earned but blank; they still count for the streak.
- Rest days work by calendar week, starting on the user's first weekday.
