import Core
import SwiftUI

extension Path {
    /// A path from SVG path data. Bad data gives an empty path (and stops a debug build).
    init(svg data: String) {
        self.init()
        guard let commands = SVGPath.parse(data) else {
            assertionFailure("Bad path data: \(data)")
            return
        }
        for command in commands {
            switch command {
            case .move(let point): move(to: CGPoint(point))
            case .line(let point): addLine(to: CGPoint(point))
            case .quad(let control, let to): addQuadCurve(to: CGPoint(to), control: CGPoint(control))
            case .cubic(let control1, let control2, let to): addCurve(to: CGPoint(to), control1: CGPoint(control1), control2: CGPoint(control2))
            case .close: closeSubpath()
            }
        }
    }
}

extension CGPoint {
    init(_ point: Point2) {
        self.init(x: point.x, y: point.y)
    }
}

/// One shape of a drawing, in the drawing's own coordinates (its SVG viewBox).
struct VectorShape {
    enum Geometry {
        case path(Path)
        case rect(CGRect, radius: CGFloat)
        case circle(center: CGPoint, radius: CGFloat)
        case text(String, at: CGPoint, size: CGFloat, black: Bool)
    }

    var geometry: Geometry
    var fill: Color?
    var stroke: Color?
    var lineWidth: CGFloat = 0
    var dash: [CGFloat] = []
    var rounded = true
    /// SVG's default fill rule is nonzero. Even-odd cuts holes, as in a QR code's corner squares.
    var evenOdd = false
    var transform: CGAffineTransform = .identity

    static func path(_ data: String, fill: Color? = nil, stroke: Color? = nil, width: CGFloat = 0, dash: [CGFloat] = [], rounded: Bool = true, evenOdd: Bool = false) -> VectorShape {
        VectorShape(geometry: .path(Path(svg: data)), fill: fill, stroke: stroke, lineWidth: width, dash: dash, rounded: rounded, evenOdd: evenOdd)
    }

    static func rect(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, radius: CGFloat = 0, fill: Color? = nil, stroke: Color? = nil, lineWidth: CGFloat = 0) -> VectorShape {
        VectorShape(geometry: .rect(CGRect(x: x, y: y, width: width, height: height), radius: radius), fill: fill, stroke: stroke, lineWidth: lineWidth)
    }

    static func circle(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, fill: Color? = nil, stroke: Color? = nil, width: CGFloat = 0) -> VectorShape {
        VectorShape(geometry: .circle(center: CGPoint(x: x, y: y), radius: radius), fill: fill, stroke: stroke, lineWidth: width)
    }

    /// Stamp lettering, centered on `at` like SVG's `text-anchor="middle"` with `y` at the baseline.
    static func text(_ string: String, _ x: CGFloat, _ y: CGFloat, size: CGFloat, black: Bool = true, fill: Color) -> VectorShape {
        VectorShape(geometry: .text(string, at: CGPoint(x: x, y: y), size: size, black: black), fill: fill)
    }

    /// SVG's `rotate(degrees cx cy)`.
    func rotated(_ degrees: CGFloat, around x: CGFloat, _ y: CGFloat) -> VectorShape {
        var copy = self
        copy.transform = copy.transform
            .concatenating(CGAffineTransform(translationX: -x, y: -y))
            .concatenating(CGAffineTransform(rotationAngle: degrees * .pi / 180))
            .concatenating(CGAffineTransform(translationX: x, y: y))
        return copy
    }

    /// SVG's `translate(x y) scale(s)`, applied after any transform the shape already has.
    func placed(at x: CGFloat, _ y: CGFloat, scale: CGFloat = 1) -> VectorShape {
        var copy = self
        copy.transform = copy.transform
            .concatenating(CGAffineTransform(scaleX: scale, y: scale))
            .concatenating(CGAffineTransform(translationX: x, y: y))
        return copy
    }
}

/// A drawing made of shapes in a fixed coordinate space, scaled to fit its frame.
struct VectorDrawing {
    var size: CGSize
    var shapes: [VectorShape]

    init(width: CGFloat, height: CGFloat, shapes: [VectorShape]) {
        size = CGSize(width: width, height: height)
        self.shapes = shapes
    }

    /// Every shape moved and scaled, to place this drawing inside another.
    func placed(at x: CGFloat, _ y: CGFloat, scale: CGFloat = 1) -> [VectorShape] {
        shapes.map { $0.placed(at: x, y, scale: scale) }
    }
}

/// Draws a `VectorDrawing`, keeping its proportions. Decorative unless given a label.
struct VectorImage: View {
    let drawing: VectorDrawing

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / drawing.size.width, size.height / drawing.size.height)
            let offset = CGPoint(
                x: (size.width - drawing.size.width * scale) / 2,
                y: (size.height - drawing.size.height * scale) / 2
            )
            context.translateBy(x: offset.x, y: offset.y)
            context.scaleBy(x: scale, y: scale)
            for shape in drawing.shapes {
                Self.draw(shape, in: context)
            }
        }
        .aspectRatio(drawing.size, contentMode: .fit)
    }

    private static func draw(_ shape: VectorShape, in context: GraphicsContext) {
        switch shape.geometry {
        case .text(let string, let point, let size, let black):
            guard let fill = shape.fill else { return }
            var context = context
            context.concatenate(shape.transform)
            let font = Font.custom(black ? "BigShouldersDisplay-Black" : "BigShouldersDisplay-Bold", fixedSize: size)
            let resolved = context.resolve(Text(verbatim: string).font(font).foregroundStyle(fill))
            // SVG puts the baseline at y, centered on x.
            let measured = resolved.measure(in: CGSize(width: 1000, height: 1000))
            let baseline = resolved.firstBaseline(in: measured)
            context.draw(resolved, at: CGPoint(x: point.x - measured.width / 2, y: point.y - baseline), anchor: .topLeading)
            return
        default:
            break
        }
        let path: Path = switch shape.geometry {
        case .path(let path): path
        case .rect(let rect, let radius): radius > 0 ? Path(roundedRect: rect, cornerRadius: radius) : Path(rect)
        case .circle(let center, let radius): Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        case .text: Path()
        }
        let placed = path.applying(shape.transform)
        if let fill = shape.fill {
            context.fill(placed, with: .color(fill), style: FillStyle(eoFill: shape.evenOdd))
        }
        if let stroke = shape.stroke, shape.lineWidth > 0 {
            let style = StrokeStyle(
                lineWidth: shape.lineWidth,
                lineCap: shape.rounded ? .round : .butt,
                lineJoin: shape.rounded ? .round : .miter,
                dash: shape.dash
            )
            // Strokes follow the transform's scale, as in SVG.
            var stroked = context
            stroked.concatenate(shape.transform)
            stroked.stroke(path, with: .color(stroke), style: style)
        }
    }
}
