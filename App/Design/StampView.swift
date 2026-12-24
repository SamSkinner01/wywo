import Core
import SwiftUI

/// What a stamp cell shows.
enum StampArt: Equatable {
    /// A place or everyday stamp, drawn from its parts.
    case stamp(design: StampDesign, drawing: String, name: String, line: String?)
    /// A rest day covered by the streak.
    case rest
    /// A day not stamped (yet): a dashed ring, with the date inside if `day` is given.
    case open(day: Int?, earned: Bool)
}

/// Stamp inks in the app's colors.
extension StampDesign.Ink {
    /// The ink as a color: blue is the app's ink, red its stamp red, yellow its sun.
    var color: Color {
        switch self {
        case .blue: .ink
        case .red: .stampRed
        case .yellow: .sun
        }
    }
}

/// Draws a stamp cell's art: a stamp turned as its design says, a rest day, or a dashed ring.
struct StampView: View {
    let art: StampArt
    /// Extra turn on top of the stamp's own, for a traveler's crooked stamp.
    var extraTurn: Double = 0

    var body: some View {
        VectorImage(drawing: drawing)
            .rotationEffect(.degrees(turn + extraTurn))
    }

    private var turn: Double {
        switch art {
        case .stamp(let design, _, _, _): Double(design.turn)
        case .rest: 4
        case .open: 0
        }
    }

    private var drawing: VectorDrawing {
        switch art {
        case .stamp(let design, let icon, let name, let line):
            Self.stampDrawing(design: design, icon: icon, name: name, line: line)
        case .rest:
            VectorDrawing(width: 100, height: 100, shapes: [
                .path(Drawings.frames[1], stroke: .muted, width: 3, dash: [6, 5]),
                .text(String(localized: "REST"), 50, 57, size: 22, fill: .muted),
            ])
        case .open(let day, let earned):
            VectorDrawing(width: 100, height: 100, shapes: [
                .path(Drawings.frames[0], stroke: earned ? .ink : .faint, width: 2.5, dash: [6, 6]),
            ] + (day.map { [.text($0.formatted(), 50, 59, size: 26, fill: earned ? .ink : .muted)] } ?? []))
        }
    }

    /// A place or everyday stamp, built from its design's frame, ink and detail, its icon and its name in capitals.
    /// With a `line`, the name sits higher and the line goes under it in smaller letters.
    static func stampDrawing(design: StampDesign, icon: String, name: String, line: String?) -> VectorDrawing {
        let inkColor = design.ink.color
        let foreground: Color = design.solid ? (design.ink == .yellow ? .ink : .white) : inkColor
        let back: Color = design.solid ? inkColor : .white
        let detail = Drawings.details[design.detail % Drawings.details.count]
        let upper = name.uppercased()
        let length = CGFloat(max(upper.count, 1))
        var shapes: [VectorShape] = [
            .path(Drawings.frames[design.frame % Drawings.frames.count], fill: back, stroke: inkColor, width: 3),
        ]
        if !detail.path.isEmpty {
            shapes.append(.path(detail.path, stroke: foreground, width: 1.2, dash: detail.dash))
        }
        shapes.append(VectorShape.path(Drawings.icon(for: icon), fill: back, stroke: foreground, width: 2.8).placed(at: 6.5, 1, scale: 0.87))
        if let line {
            shapes.append(.text(upper, 50, 73, size: min(15, (1560 / length).rounded() / 10), fill: foreground))
            shapes.append(.text(line.uppercased(), 50, 82, size: 7.5, black: false, fill: foreground))
        } else {
            shapes.append(.text(upper, 50, 78, size: min(16, (1500 / length).rounded() / 10), fill: foreground))
        }
        return VectorDrawing(width: 100, height: 100, shapes: shapes)
    }
}

/// A traveler, drawn from the designs.
struct TravelerImage: View {
    let traveler: Traveler

    var body: some View {
        VectorImage(drawing: Drawings.traveler(traveler))
    }
}
