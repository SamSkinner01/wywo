# The app layer

One model object, one journey object, and screens that read them. The full-screen moments (Out, Get back in, the return, the traveler's stamp) are covers that the model chooses.

## AppModel

``/WYWO/AppModel`` is a `@MainActor @Observable` class, created once by ``/WYWO/AppDelegate`` and put in the SwiftUI environment. It holds:

- trips, records and events, read from the shared folder;
- paired tags and codes;
- Screen Time access and notification status;
- `message`, an error or notice that ``/WYWO/RootView`` shows as an alert.

Every action lives here, not in views: ``/WYWO/AppModel/startManualTrip(until:)``, ``/WYWO/AppModel/saveRegularTrip(_:)``, ``/WYWO/AppModel/setTrip(_:on:)``, ``/WYWO/AppModel/deleteRegularTrip(_:)``, ``/WYWO/AppModel/endEarly(_:method:)``, ``/WYWO/AppModel/pairTag()``, ``/WYWO/AppModel/pairCode(token:)``, ``/WYWO/AppModel/forget(_:)``, ``/WYWO/AppModel/startTour()``. An action that can fail returns `false` and sets `message`.

``/WYWO/AppModel/refresh(catchUp:)`` re-reads everything. It runs when the app becomes active (with catch-up), on the extensions' Darwin ping, and after each action.

## Journey

``/WYWO/Journey`` is also `@MainActor @Observable`. It owns the ``/WYWO/Profile``, stamps, visits, earned days and streak, and decides what to show after a trip (``/WYWO/Journey/pendingReturn``) and whether a traveler's 12:01 stamp is waiting (``/WYWO/Journey/pendingTravelerStamp``). ``/WYWO/Journey/update(records:now:)`` runs on every refresh. ``/WYWO/Journey/startDay`` is where the passport begins: the day setup finished, or an earlier trip's day.

## Screens and covers

``/WYWO/RootView`` shows the passport from the first launch, with one full-screen cover chosen by ``/WYWO/AppModel/cover``, in the order ``/Core/CoverOrder`` gives:

| Cover | When |
|---|---|
| `.getBackIn` | The user asked to get back in early from a running trip. |
| `.out` | A trip is running. The passport, and any earlier trip's letter and stamp, wait until it ends. |
| `.returnTrip` | A trip ended and its return screen hasn't been seen. ``/Core/Returns/pick(_:seen:earned:calendar:)`` chooses which. |
| `.travelerStamp` | A traveler stamped a day at 12:01 that the user hasn't seen. |

Nothing about an earlier trip holds up the next one. The monitor starts a scheduled trip whether or not the last one was stamped or its return seen, and the return screen can be left with “Stamp later”. A day left that way can still be stamped from its letter in the passport until midnight.

## First launch and Show me around

There's no setup. The first time ``/WYWO/Journey`` loads, it sets `profile.setupDone` (named for the setup screens older builds had) and the start day, which turns on stamps, places and return screens. Screen Time access is asked for the first time apps are chosen, and notifications just before the first trip starts or is saved, by ``/WYWO/AppModel/requestNotifications()``.

The passport then offers “Show me around” (``/WYWO/AppModel/offerTourIfNew()``), once, when no cover is showing. ``/WYWO/AppModel/tour`` holds where it is: the offer, a step of ``/WYWO/TourStep/all``, or the goals at the end. Settings can start it again.

The tour points at the real passport. Each part it's about is marked with `tourTarget(_:)`, which publishes the part's bounds through ``/WYWO/TourTargetsKey``. ``/WYWO/TourOverlay``, laid over the passport with `overlayPreferenceValue`, dims everything but that part and puts the step's card below it, above it, or at the edge with more room. The passport scrolls the part into view first, which matters at large text sizes. While the tour shows, the passport is hidden from VoiceOver, the card is modal, and each card says where its part is.

Covers close only through the model, never by swiping. Screens live in `App/Screens/`, one file per area.

## Design system

`App/Design/` holds the look:

- ``/WYWO/Metrics`` and the color and font extensions in `Theme.swift`: ink `#1B2C8F`, sun `#F7C52B`, stamp red `#D9341F`, paper `#EDF0F4`. Big Shoulders Display for headings, Instrument Sans for text, Shantell Sans for letters, all bundled with their licenses.
- Shared views in `Components.swift`: ``/WYWO/Poster`` (a page with pinned buttons), ``/WYWO/Heading``, ``/WYWO/FieldLabel``, ``/WYWO/PrimaryButtonStyle``, ``/WYWO/OptionButtonStyle``, ``/WYWO/LinkButtonStyle``.
- ``/WYWO/Drawings``: the travelers and scenes as vector drawings copied from the designs' SVG.

Corners are 6 points, lines 2 to 3 points, no gradients or shadows.

## Accessibility

Every screen supports VoiceOver, Dynamic Type and Reduce Motion. Press-and-hold has a VoiceOver action that does the same thing (``/WYWO/HoldToStampButton``). Time fields can be adjusted by swiping up or down (``/WYWO/TimeField``).
