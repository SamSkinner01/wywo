# Add a screen

Screens are SwiftUI views in `App/Screens/`, built from the design system's pieces so they share one look.

## Steps

1. **Start from ``/WYWO/Poster``.** It scrolls, pins the buttons at the bottom, and sets the background and ink colors.

```swift
struct ExampleScreen: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Poster {
            Heading("Example")
            FieldLabel("Days out")
            Text("\(model.journey.streak.count) in a row")
                .font(.text(18))
        } actions: {
            Button("Done") { model.message = nil }
                .buttonStyle(PrimaryButtonStyle())
        }
    }
}
```

2. **Read state from the model, act through it.** Views read ``/WYWO/AppModel`` from the environment and call its methods. Don't write files or call Screen Time APIs from a view.
3. **Use the design system.** ``/WYWO/Heading`` for titles, ``/WYWO/FieldLabel`` above fields, `fieldBox()` for field outlines, ``/WYWO/PrimaryButtonStyle``, ``/WYWO/OptionButtonStyle`` and ``/WYWO/LinkButtonStyle`` for buttons, and the colors in `Theme.swift`. Corners are 6 points; no gradients or shadows.
4. **Put every word in the catalog.** See [Add user-facing text](<doc:strings>).
5. **Add a sample route** in ``/WYWO/SampleData`` so others can open it. See [See any screen](<doc:sample-screens>).

## Accessibility checklist

- **VoiceOver.** Every control has a label that says what it does. Decorative drawings are `accessibilityHidden(true)`. Group a number and its words with `accessibilityElement(children: .combine)`.
- **Gestures.** Press-and-hold and swipes need an `accessibilityAction` or `accessibilityAdjustableAction` that does the same thing, as ``/WYWO/HoldToStampButton`` and ``/WYWO/TimeField`` do.
- **Dynamic Type.** Use the app's font helpers, which scale with the user's text size. Check the largest sizes: nothing may be cut off, and fixed heights must not trap text.
- **Reduce Motion.** Read `accessibilityReduceMotion` and replace movement with a fade or nothing.

## Showing a full-screen moment

Screens that take over the app (Out, Get back in, the return) are covers chosen by ``/WYWO/AppModel/cover``, not pushed. Add a case to ``/WYWO/Cover`` and to ``/WYWO/AppModel/cover``, and close it through the model. See [The app layer](<doc:app-layer>).
