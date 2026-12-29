import SwiftUI

/// The big filled button at the bottom of most screens.
struct PrimaryButtonStyle: ButtonStyle {
    var background: Color = .ink
    var foreground: Color = .white

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.textStrong(18))
            .multilineTextAlignment(.center)
            .foregroundStyle(foreground)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: Metrics.primaryHeight)
            .background(background.opacity(configuration.isPressed ? 0.85 : 1), in: RoundedRectangle(cornerRadius: Metrics.corner))
            .modifier(DimWhenDisabled())
            .contentShape(RoundedRectangle(cornerRadius: Metrics.corner))
    }
}

/// The underlined text button under a primary one.
struct LinkButtonStyle: ButtonStyle {
    var color: Color = .ink
    var underlined = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.text(16))
            .underline(underlined)
            .multilineTextAlignment(.center)
            .foregroundStyle(color.opacity(configuration.isPressed ? 0.7 : 1))
            .frame(maxWidth: .infinity, minHeight: Metrics.linkHeight)
            .contentShape(Rectangle())
    }
}

/// A choice in a group, such as "When I say so" or a weekday. Filled when chosen.
struct OptionButtonStyle: ButtonStyle {
    var isOn: Bool
    var onColor: Color = .ink
    var offColor: Color = .white
    var lineColor: Color = .ink
    var shape: OptionShape = .rounded
    var minHeight: CGFloat = 48

    /// The button's outline.
    enum OptionShape {
        /// A rectangle with rounded corners.
        case rounded
        /// A capsule, as for the weekdays.
        case capsule
    }

    func makeBody(configuration: Configuration) -> some View {
        let fill = isOn ? onColor : offColor
        let text = isOn ? offColor : onColor
        configuration.label
            .font(.textStrong(16))
            .foregroundStyle(text)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: minHeight)
            .background {
                switch shape {
                case .rounded:
                    RoundedRectangle(cornerRadius: Metrics.corner).fill(fill)
                    RoundedRectangle(cornerRadius: Metrics.corner).strokeBorder(lineColor, lineWidth: Metrics.line)
                case .capsule:
                    Capsule().fill(fill)
                    Capsule().strokeBorder(lineColor, lineWidth: Metrics.line)
                }
            }
            .opacity(configuration.isPressed ? 0.8 : 1)
            .modifier(DimWhenDisabled())
            .contentShape(Rectangle())
    }
}

/// Disabled buttons fade, so a button that can't be used doesn't look like one that can.
struct DimWhenDisabled: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content.opacity(isEnabled ? 1 : 0.4)
    }
}

/// A suggestion chip, such as "learn guitar".
struct ChipButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.text(16))
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 15)
            .frame(minHeight: 44)
            .overlay(Capsule().strokeBorder(Color.ink, lineWidth: Metrics.line))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Capsule())
    }
}

/// The designs' switch: an outlined track with a yellow knob when on.
struct InkToggleStyle: ToggleStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        Button {
            if reduceMotion {
                configuration.isOn.toggle()
            } else {
                withAnimation(.easeOut(duration: 0.15)) { configuration.isOn.toggle() }
            }
        } label: {
            HStack(spacing: 16) {
                configuration.label
                    .frame(maxWidth: .infinity, alignment: .leading)
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(configuration.isOn ? Color.ink : Color.white)
                        .overlay(Capsule().strokeBorder(Color.ink, lineWidth: Metrics.thickLine))
                        .frame(width: 60, height: 34)
                    Circle()
                        .fill(configuration.isOn ? Color.sun : Color.ink)
                        .frame(width: 22, height: 22)
                        .padding(.horizontal, 6)
                }
                .frame(minHeight: 44)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

/// White card with a thick ink border.
struct CardModifier: ViewModifier {
    var padding = EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14)

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white, in: RoundedRectangle(cornerRadius: Metrics.corner))
            .overlay(RoundedRectangle(cornerRadius: Metrics.corner).strokeBorder(Color.ink, lineWidth: Metrics.thickLine))
    }
}

extension View {
    /// Puts the view on a white card with a thick ink border. See ``CardModifier``.
    func card(padding: EdgeInsets = EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14)) -> some View {
        modifier(CardModifier(padding: padding))
    }

    /// A field-like box: white with a 2-point ink border.
    func fieldBox(minHeight: CGFloat = 50) -> some View {
        padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
            .background(Color.white, in: RoundedRectangle(cornerRadius: Metrics.corner))
            .overlay(RoundedRectangle(cornerRadius: Metrics.corner).strokeBorder(Color.ink, lineWidth: Metrics.line))
    }
}

/// A label above a field or group: 17 points, semibold.
struct FieldLabel: View {
    let text: Text
    var color: Color = .ink

    init(_ key: LocalizedStringKey, color: Color = .ink) {
        text = Text(key)
        self.color = color
    }

    var body: some View {
        text
            .font(.textStrong(17))
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 2)
    }
}

/// A row that looks like a field: a value on the left and "Choose" or "Change" on the right.
struct FieldButtonLabel: View {
    let value: Text
    let action: Text

    var body: some View {
        HStack(spacing: 12) {
            value
                .font(.text(17))
                .frame(maxWidth: .infinity, alignment: .leading)
            action
                .font(.textStrong(17))
                .underline()
        }
        .foregroundStyle(Color.ink)
        .fieldBox()
    }
}

/// The layout most screens share: a colored page, a scrolling body and buttons pinned at the bottom.
struct Poster<Content: View, Actions: View>: View {
    /// The page's color, behind the buttons too.
    var background: Color = .paper
    /// The space between the body's sections.
    var spacing: CGFloat = Metrics.gap
    /// The scrolling body.
    @ViewBuilder var content: Content
    /// The buttons pinned at the bottom.
    @ViewBuilder var actions: Actions

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: spacing) {
                content
            }
            .padding(.horizontal, Metrics.sidePadding)
            .padding(.top, 24)
            .padding(.bottom, 16)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(SampleData.scrollAnchor)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 6) {
                actions
            }
            .padding(.horizontal, Metrics.sidePadding)
            .padding(.top, 8)
            .padding(.bottom, 12)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            .background(background)
        }
        .background(background.ignoresSafeArea())
        .foregroundStyle(Color.ink)
    }
}

extension Poster where Actions == EmptyView {
    /// A poster with no buttons at the bottom.
    init(background: Color = .paper, spacing: CGFloat = Metrics.gap, @ViewBuilder content: () -> Content) {
        self.background = background
        self.spacing = spacing
        self.content = content()
        self.actions = EmptyView()
    }
}

/// A settings row: a bold title, a line of detail and a chevron.
struct SettingsRowLabel: View {
    let title: Text
    let detail: Text?
    /// The mark at the end: a chevron for a screen in the app, an arrow for a web page.
    var symbol = "chevron.right"

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                title.font(.textStrong(17))
                if let detail { detail.font(.text(15)) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .accessibilityHidden(true)
        }
        .foregroundStyle(Color.ink)
        .padding(.vertical, 8)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
    }
}

/// A rule between settings rows.
struct RowDivider: View {
    var body: some View {
        Rectangle().fill(Color.line).frame(height: Metrics.line)
    }
}

extension View {
    /// Plays an animation only when Reduce Motion is off.
    func motionAware<V: Equatable>(_ animation: Animation, value: V, reduceMotion: Bool) -> some View {
        self.animation(reduceMotion ? nil : animation, value: value)
    }
}
