# Write documentation

This site is built with Swift-DocC, which ships with Xcode. It has three parts: these guides, and a reference for each module generated from the code's `///` comments.

## Overview

| Part | Source | Built from |
|---|---|---|
| Guides | `docs/dev/Guides.docc/` | Markdown articles |
| ``/Core`` | `Core/Sources/Core/` and `Core/Sources/Core/Core.docc/` | Doc comments, plus a landing page that groups the symbols |
| ``/WYWO`` | `App/`, `Shared/` and `App/WYWO.docc/` | Doc comments, plus a landing page and extension files |

Nothing generated is committed. CI builds the site on every push, and a broken link fails the build.

## Build and preview

```sh
scripts/build-docs.sh            # writes the site to build/docs/site
scripts/build-docs.sh --serve    # then serves it at http://localhost:8000/documentation/
```

The script does four things:

1. Runs `xcodebuild docbuild` on the WYWO scheme. This compiles every target and writes each module's symbol graph.
2. Runs `docc convert` for Core, then for the app, then for the guides. Each one gets the archives built before it as dependencies, so a guide can link to ``/Core/TripLog`` and to ``/WYWO/AppModel``. Warnings are errors.
3. Merges the three archives into one site with `docc merge`.
4. With `--serve`, serves it with Python's built-in web server. DocC sites need a server; opening `index.html` from disk shows a blank page.

To host the site under a path such as `https://example.com/wywo/`, set the path first: `DOCS_BASE_PATH=wywo scripts/build-docs.sh`.

> Note: Xcode's **Product ▸ Build Documentation** shows one module at a time in Xcode's documentation window. It's handy while writing a doc comment, but the guides aren't part of any target, and links across modules only resolve in the script's build.

## Doc comments

Every type and member that someone else will call gets a `///` comment. Write it for a reader who has never seen the code.

```swift
/// When it ends: the next time the clock shows `backAt` after `now`, in `calendar`'s time zone. Later today if
/// that's still ahead, otherwise tomorrow. A time skipped by a clock change moves to the next one that exists.
public static func end(backAt: ClockTime, after now: Date, calendar: Calendar) -> Date?
```

Links to other code look like this, and become links on the page:

```swift
/// The latest run of each trip. See ``TripRunState`` and ``TripLog/records(from:)``.
```

- **First sentence: what it is or does.** It becomes the summary in lists and search results. Start with a noun phrase for types and properties, a verb for functions.
- **Then the why and the edges.** Midnight, time zones, duplicates, what nil means, what happens when it fails.
- **Link other code with double backticks**, as in the example above. Methods need their full name with argument labels. In `App/` and `Shared/`, name Core types in single backticks: those links would cross modules, which only the script's build resolves.
- **Document all parameters or none.** `- Parameters:`, `- Returns:` and `- Throws:` get their own sections. If a comment lists one parameter it must list them all, or DocC warns and the build fails.
- **Plain words.** Short sentences, no jargon a newcomer wouldn't know.

The ``/Core`` reference covers Core's public declarations. The ``/WYWO`` reference covers the internal declarations of the app and `Shared/`, because an app has no public API. Private declarations are left out, so mark anything that isn't meant to be called from elsewhere `private`. The three extensions' own classes are described in <doc:extensions> instead.

## Organize the reference

Each module's landing page (`Core.docc/Core.md` and `WYWO.docc/WYWO.md`) groups its types under `## Topics`. A type that isn't listed lands in an automatic group at the end, such as “Structures”, so add a new type to the topic it belongs to.

A type with many members can have its own extension file in the catalog that groups them, like `App/WYWO.docc/AppModel.md`:

```markdown
# ``AppModel``

## Topics

### Starting trips

- ``startManualTrip(until:)``
```

## Guides

Each guide is one Markdown file in `docs/dev/Guides.docc/`. The groups and their order on the start page come from the `## Topics` section of `Guides.md`, so list a new guide there.

- The first `#` heading is the title, and the first paragraph is the summary shown in lists.
- Link to another guide with `<doc:trip-log>`, or with your own words: `[the trip log](<doc:trip-log>)`.
- Link to code with double backticks and a leading slash and module name, as below. Guides live outside both modules, so the module is needed.
- Asides start a quote with `Note:`, `Tip:`, `Important:` or `Warning:`, as in `> Note: Text.`
- Images go in `Resources/` and are named without their extension: `![The event log](testing)`. Name a screenshot `name@2x.png` so it shows at half its pixel size. A `name~dark.png` beside it is used in dark mode.

```markdown
Each run is folded by ``/Core/TripLog/records(from:)``, and ``/WYWO/TripEngine`` writes the events.
See <doc:trip-log>, or [the trip log](<doc:trip-log>).

> Note: Starts and ends can be written twice.

![The event log](testing)
```

DocC's full syntax is in [Apple's DocC documentation](https://www.swift.org/documentation/docc/).

## The product page and user guide

The product page and its “Need help?” guide are one hand-written page in `docs/site/user/`, with screenshots from <doc:sample-screens>. Update it when what users see changes, and keep the product page's claims true (see `docs/site/README.md`).
