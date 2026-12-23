import SwiftUI

/// The spec's colors (SPEC §13), plus the few tints the designs use.
extension Color {
    static let ink = Color(hex: 0x1B2C8F)
    static let inkDeep = Color(hex: 0x101B5C)
    static let stampRed = Color(hex: 0xD9341F)
    static let stampRedDeep = Color(hex: 0xA32212)
    static let sun = Color(hex: 0xF7C52B)
    static let paper = Color(hex: 0xEDF0F4)
    static let line = Color(hex: 0xC3CAE3)
    /// Dashed outlines of days not stamped yet.
    static let faint = Color(hex: 0xA9B1D6)
    static let muted = Color(hex: 0x5562A8)
    static let dashed = Color(hex: 0x7F8AC4)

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
    static func heading(_ size: CGFloat, relativeTo style: TextStyle = .largeTitle) -> Font {
        .custom("BigShouldersDisplay-Black", size: size, relativeTo: style)
    }

    static func headingBold(_ size: CGFloat, relativeTo style: TextStyle = .title) -> Font {
        .custom("BigShouldersDisplay-Bold", size: size, relativeTo: style)
    }

    static func text(_ size: CGFloat, relativeTo style: TextStyle = .body) -> Font {
        .custom("InstrumentSans-Regular", size: size, relativeTo: style)
    }

    static func textStrong(_ size: CGFloat, relativeTo style: TextStyle = .body) -> Font {
        .custom("InstrumentSans-SemiBold", size: size, relativeTo: style)
    }

    static func letter(_ size: CGFloat, relativeTo style: TextStyle = .body) -> Font {
        .custom("ShantellSans-Regular", size: size, relativeTo: style)
    }
}

/// Corners are 6 points and lines 2 to 3 points. No gradients or shadows.
enum Metrics {
    static let corner: CGFloat = 6
    static let line: CGFloat = 2
    static let thickLine: CGFloat = 3
    static let sidePadding: CGFloat = 24
    static let gap: CGFloat = 22
    static let primaryHeight: CGFloat = 58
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
