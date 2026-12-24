import SwiftUI

/// The spec's colors (SPEC §13), plus the few tints the designs use.
extension Color {
    /// The spec's Ink: text, outlines and most buttons.
    static let ink = Color(hex: 0x1B2C8F)
    /// A darker ink.
    static let inkDeep = Color(hex: 0x101B5C)
    /// The spec's Red.
    static let stampRed = Color(hex: 0xD9341F)
    /// A darker red: the hold-to-stamp button filling up while it's pressed.
    static let stampRedDeep = Color(hex: 0xA32212)
    /// The spec's Yellow.
    static let sun = Color(hex: 0xF7C52B)
    /// The spec's Paper: most screens' background.
    static let paper = Color(hex: 0xEDF0F4)
    /// The spec's Line: the rules between settings rows.
    static let line = Color(hex: 0xC3CAE3)
    /// Dashed outlines of days not stamped yet.
    static let faint = Color(hex: 0xA9B1D6)
    /// Quieter ink, such as the passport's weekday letters and rest days.
    static let muted = Color(hex: 0x5562A8)
    /// The ring where a stamp goes, before it's pressed.
    static let dashed = Color(hex: 0x7F8AC4)

    /// A color from a hex number such as `0x1B2C8F`, as the designs write it.
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// Headings in Big Shoulders Display 900 (uppercase), text in Instrument Sans, letters in Shantell Sans.
/// Every size scales with Dynamic Type, relative to the text style it stands in for.
extension Font {
    /// Big Shoulders Display Black: headings and big numbers.
    static func heading(_ size: CGFloat, relativeTo style: TextStyle = .largeTitle) -> Font {
        .custom("BigShouldersDisplay-Black", size: size, relativeTo: style)
    }

    /// Big Shoulders Display Bold.
    static func headingBold(_ size: CGFloat, relativeTo style: TextStyle = .title) -> Font {
        .custom("BigShouldersDisplay-Bold", size: size, relativeTo: style)
    }

    /// Instrument Sans Regular: body text.
    static func text(_ size: CGFloat, relativeTo style: TextStyle = .body) -> Font {
        .custom("InstrumentSans-Regular", size: size, relativeTo: style)
    }

    /// Instrument Sans SemiBold: labels and emphasis.
    static func textStrong(_ size: CGFloat, relativeTo style: TextStyle = .body) -> Font {
        .custom("InstrumentSans-SemiBold", size: size, relativeTo: style)
    }

    /// Shantell Sans Regular: what the travelers say, and the goals as the user types them.
    static func letter(_ size: CGFloat, relativeTo style: TextStyle = .body) -> Font {
        .custom("ShantellSans-Regular", size: size, relativeTo: style)
    }
}

/// Sizes the screens share. Corners are 6 points and lines 2 to 3 points. No gradients or shadows.
enum Metrics {
    /// The corner radius of cards, fields and buttons.
    static let corner: CGFloat = 6
    /// Most borders and rules.
    static let line: CGFloat = 2
    /// Heavier borders, such as a card's.
    static let thickLine: CGFloat = 3
    /// The space between a screen's content and its sides.
    static let sidePadding: CGFloat = 24
    /// The space between a ``Poster``'s sections, unless it's given another.
    static let gap: CGFloat = 22
    /// The least height of a ``PrimaryButtonStyle`` button.
    static let primaryHeight: CGFloat = 58
    /// The least height of a ``LinkButtonStyle`` button.
    static let linkHeight: CGFloat = 44
}

/// A screen heading: Big Shoulders, uppercase, tight lines.
struct Heading: View {
    let text: Text
    var size: CGFloat = 62
    var color: Color = .ink

    init(_ text: Text, size: CGFloat = 62, color: Color = .ink) {
        self.text = text
        self.size = size
        self.color = color
    }

    init(_ key: LocalizedStringKey, size: CGFloat = 62, color: Color = .ink) {
        self.init(Text(key), size: size, color: color)
    }

    var body: some View {
        text
            .font(.heading(size))
            .textCase(.uppercase)
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}
