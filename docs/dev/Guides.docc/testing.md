# Testing and CI

Core has Swift Testing tests for every rule. CI runs them on the Mac and on an iOS simulator, and builds the app and its extensions.

## Running tests

| Command | Runs |
|---|---|
| `cd Core && swift test` | Core's tests on the Mac. Fast; use it while working. |
| `cd Core && swift test --filter Streak` | Only tests whose names match. |
| `scripts/ci.sh` | Everything CI runs: Core on the Mac, Core on the newest iPhone simulator, unsigned debug and release builds of all four targets, and the documentation site. The release build catches code that only compiles with `DEBUG`. |

The tests live in `Core/Tests/CoreTests/`, one file per area: days, the trip log, runs, schedules, stamps, places, letters, the passport calendar and hand-started trips.

## Writing tests

- Use Swift Testing: `@Suite`, `@Test`, `#expect`, `#require`.
- Never depend on the machine's clock or zone. Use the helpers in `Support.swift` (see [Change a rule in Core](<doc:core-rules>)).
- Name a test as a sentence about the behavior: `endsTomorrowIfThatTimeHasPassed`.
- Test the edges: midnight, clock changes, time zone changes, empty and duplicated logs.
- Letters are tested with fake models that conform to ``/Core/LetterModel``.

## CI

CI is a Forgejo Actions workflow, `.forgejo/workflows/ios-tests.yml`. It runs on every push and pull request, on the self-hosted runner labelled `mac-studio-host`, which needs Xcode and an iPhone simulator installed.

```yaml
jobs:
  test:
    runs-on: mac-studio-host
    timeout-minutes: 45
    steps:
      - uses: actions/checkout@v4
      - name: Xcode version
        run: xcodebuild -version
      - name: Test and build
        run: scripts/ci.sh
```

`scripts/ci.sh` picks the newest iPhone simulator on the machine, so the runner doesn't need a particular model. Its last step runs `scripts/build-docs.sh`, so a doc comment or guide that links to code that no longer exists fails CI (see <doc:writing-docs>).

## What tests can't prove

Blocking, the monitor extension, the blocked screen, NFC and notifications only work on a real iPhone with a signed build. Check them by hand on a device; see [Work on an extension](<doc:extensions>).
