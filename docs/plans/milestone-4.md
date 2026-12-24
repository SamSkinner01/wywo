# Milestone 4: generated letters

## Changed by the supervisor (2026-12-23)

Generated letters are off for version 1 (`LetterWriter.enabled = false`). Instead, every place letter is
written ahead and read by the supervisor before it ships: Claude drafted Walt's and Dot's letters for the
17 ready places that lacked them, in `App/Places/places.json`, and checked each against the rules below.
Letters a phone saved while generation was on aren't shown. The code, its tests and the testing screen
stay, so turning it back on later is one line. This replaces SPEC §7's "generated letter first" for
version 1, and the build plan's 50-letter check isn't needed.

What SPEC §7 asks: use a generated letter if it passes the checks, otherwise the written one. Generate a few
ahead while the app is open, never at the moment of return. Prompt with the traveler's voice, 5 written
examples and the place's one checked fact. Reject a letter that's over 160 characters, has a number that
isn't in the fact, names another place, closely repeats one of the last 20, or is empty. Time back is never
written by the model.

## Files

| File | What |
|---|---|
| `Core/…/LetterCheck.swift` | The rejection rules, and tidying the model's reply. Pure, tested rule by rule |
| `Core/…/LetterPrompt.swift` | Instructions and prompt from the traveler, examples and fact |
| `Core/…/LetterMaker.swift` | A `LetterModel` protocol, and the loop: ask, tidy, check, retry up to 3 times. Tested with fake models, including a missing one |
| `Core/…/Places.swift` | `Itinerary.upcoming`: the next places in the user's order |
| `App/LetterWriter.swift` | Apple's on-device model behind `LetterModel` (iOS 26+, checked at run time), the letters made ahead, and the last 20 used |
| `App/Journey.swift` | Fills letters ahead on refresh; a day's return takes its letter once |
| `App/Screens/LetterLab.swift` | Settings → For testing → Generated letters: write letters on demand and see why any were rejected. For the "read 50 letters" check |

## How it runs

- On every refresh, if the model is available, write letters for the next 2 places in the user's order,
  for all three travelers (whoever goes is only known when the trip starts): up to 6, one at a time.
  Letters already made are kept, so this is usually nothing.
- When a day's first trip finishes, its return takes the made letter for that place and traveler, if
  any, and keeps it for that day. Otherwise the written letter, otherwise the DRAFT line.
- Letters are saved in the app's own container, not the App Group: no extension needs them.
- A made letter is dropped if the place's fact changes in an update.

## Decisions (please confirm)

1. As the spec says, a generated letter wins over a written one, Penny's included. One constant turns
   generated letters off if the 50-letter check fails.
2. Walt and Dot have fewer than 5 written lines (Walt 3, Dot 2: Cape Hatteras and lines from the designs),
   so their prompts use what there is. The prompt never includes the place's own written letter, so the
   model writes something new instead of copying it.
3. Numbers: digits and spelled-out numbers both count ("eight", "4,900", "forty-two"). "One" doesn't,
   because it's mostly not a quantity ("no one", "the one with the bridge").
4. "Names another place": any other place in places.json, or its country, and any place name Apple's
   language tagger finds that isn't in this place's name, country or fact.
5. "Repeats closely": shares at least half its word pairs, or a whole sentence of three words or more,
   with one of the last 20 letters. The same test rejects a letter that copies one of the prompt's
   examples.
6. Only place letters are generated. The day-100 return visit and the everyday stamps keep their lines.
7. Letters are generated in English, the app's only language so far.
8. Checks beyond the spec's five, because the model on this Mac broke them often. Each one falls back to
   the written letter, so none can show something worse:
   - names Penny, Walt or Dot: letters are written as the traveler, unsigned
   - a sentence that's mostly the fact: a recital, not a postcard
   - weather or a record the fact doesn't give ("cold", "tallest", "in the world"): SPEC's "never add a
     fact about a place that isn't in the data"
   - leftovers from the prompt: "[Friend's name]", markdown, a list, a "Postcard from…" title
   Greetings ("Dear friend,"), labels ("Walt:") and sign-offs ("Love, Dot", "Sincerely") are trimmed
   rather than rejected.

## What the Mac showed

I ran all 54 letters (18 places × 3 travelers) through the Mac's copy of the model four times while
tuning. The last run, with the final prompt and checks, passed 47 of 54; earlier runs passed 48 to 52
with looser checks. The checks caught copied examples, signatures, invented numbers and
other places. They can't catch everything: some letters that passed still bend the fact ("South of the
Antarctic Circle!") or add things the data doesn't say ("midnight sun"). That's what the 50-letter check
on the phone is for. If fewer than 40 of 50 would ship, set `LetterWriter.enabled` to false.

The simulator reports the model as available but refuses to run it, so letters can only be read on a phone.

## Risks

- The model on the phone may write differently from the one on this Mac, where I tune the prompt. The
  50-letter check on the phone decides.
- The model isn't on every phone (Apple Intelligence off, older phones, model still downloading). Then
  nothing changes: written letters, as now.
- Generation takes a second or two per letter and runs only while the app is open. A trip that ends
  before its letters are ready gets the written one.
