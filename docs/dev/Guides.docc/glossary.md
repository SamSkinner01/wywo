# Glossary

The words used in the code, the designs and these docs, and what each one means.

| Word | Means |
|---|---|
| Activity | A DeviceActivity registration: `trip.<uuid>` for a regular trip, `manual.<uuid>` for one started by hand. See ``/Core/TripKey``. |
| App Group | The shared container the app and its extensions all read and write. |
| Catch-up | The app repairing missed starts, ends and registrations when it opens. See ``/WYWO/AppModel/refresh(catchUp:)``. |
| Cover | A full-screen view the model chooses: Out, Get back in, the return, the traveler's stamp. See ``/WYWO/Cover``. |
| Darwin notification | A system-wide ping between processes, with no data. The extensions use one to tell the app to refresh. |
| ``/Core/DayKey`` | A calendar day such as `2026-12-23`. Once made, it doesn't depend on a time zone. |
| Earned day | A day with a finished trip. It can be stamped and counts for the streak. See ``/Core/EarnedDay``. |
| Emergency exit | Ends any trip at once, whatever its rule. Three per calendar month. |
| Event | One ``/Core/TripEvent`` in the log: `started`, `endedEarly` or `finished`. |
| Go out | Starting a trip by hand, until a chosen time. |
| Occurrence, run | One time a trip happened, named by its occurrence ID. See ``/Core/OccurrenceID``. |
| Record | A ``/Core/TripRecord``: one run, folded from its events. |
| Regular trip | A trip on a schedule: chosen weekdays, a start and an end. See ``/Core/RegularSchedule``. |
| Resume | Picking a regular trip up again after it ended early, in any way, until its scheduled end. See ``/Core/Resuming``. |
| Return | The screen after a trip: first of the day, a later trip, or ended early. |
| Run state | A trip's small ``/Core/TripRunState`` file, which makes starts and ends idempotent. |
| Selection | The apps, websites and categories a trip blocks: Apple's opaque `FamilyActivitySelection`. |
| Typed websites | Domains typed in by hand, such as youtube.com, saved with the trip and blocked by Apple's web filter. See ``/Core/Websites``. |
| Show me around | The tour offered on the first launch: it points at each part of the passport, then asks for goals. See ``/WYWO/Tour``. |
| Shield | iOS's blocked screen over an app or website. |
| Store | A named `ManagedSettingsStore` that holds a trip's shields. |
| Time back | The total length of every ended trip, early or not. |
| Token | Apple's opaque stand-in for an app, website or category. Also the random secret on a tag or QR code. |
| Traveler | Penny, Walt or Dot. See ``/Core/Traveler``. |
| Trip | A ``/WYWO/TripConfig``: what to block, when, and how to get back in. |
| Unlock rule | How a trip may be ended early. See ``/Core/UnlockRule``. |
| Visit | The place an earned day brought back. See ``/Core/PlaceVisit``. |
