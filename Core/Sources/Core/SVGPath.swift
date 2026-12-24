import Foundation

/// A point in a drawing, in the units of its path data.
public struct Point2: Hashable, Sendable {
    /// The horizontal position.
    public var x: Double
    /// The vertical position.
    public var y: Double

    /// The point at `x`, `y`.
    public init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }
}

/// A path step in absolute coordinates. Arcs and shorthand curves are turned into these.
public enum PathCommand: Hashable, Sendable {
    /// Starts a new subpath at the point.
    case move(Point2)
    /// A straight line to the point. H, V and arcs with a zero radius become these too.
    case line(Point2)
    /// A quadratic curve. T becomes one too, with its control point filled in.
    case quad(control: Point2, to: Point2)
    /// A cubic curve. S and arcs become these too.
    case cubic(control1: Point2, control2: Point2, to: Point2)
    /// Closes the subpath, back to its start.
    case close
}

/// Reads SVG path data, such as `M44 58L46.5 34H53.5Z`, so the designs' drawings can be used as they are.
public enum SVGPath {
    /// Nil if the text isn't valid path data.
    public static func parse(_ text: String) -> [PathCommand]? {
        var reader = Reader(Array(text.utf8))
        var commands: [PathCommand] = []
        var current = Point2(0, 0)
        var subpathStart = Point2(0, 0)
        // For S and T, which mirror the previous control point.
        var lastCubicControl: Point2?
        var lastQuadControl: Point2?
        var command: UInt8?

        while true {
            reader.skipSeparators()
            if reader.atEnd { break }
            if let letter = reader.letter() {
                command = letter
            } else if command == nil {
                return nil
            }
            guard let letter = command else { return nil }
            let relative = letter >= 97
            let base = relative ? current : Point2(0, 0)
            func point() -> Point2? {
                guard let x = reader.number(), let y = reader.number() else { return nil }
                return Point2(base.x + x, base.y + y)
            }

            switch letter | 0x20 {
            case UInt8(ascii: "m"):
                guard let to = point() else { return nil }
                commands.append(.move(to))
                current = to
                subpathStart = to
                lastCubicControl = nil
                lastQuadControl = nil
                // Further pairs after a move are lines.
                command = relative ? UInt8(ascii: "l") : UInt8(ascii: "L")
                continue
            case UInt8(ascii: "z"):
                commands.append(.close)
                current = subpathStart
                lastCubicControl = nil
                lastQuadControl = nil
                command = nil
                continue
            case UInt8(ascii: "l"):
                guard let to = point() else { return nil }
                commands.append(.line(to))
                current = to
                lastCubicControl = nil
                lastQuadControl = nil
            case UInt8(ascii: "h"):
                guard let x = reader.number() else { return nil }
                current = Point2(relative ? current.x + x : x, current.y)
                commands.append(.line(current))
                lastCubicControl = nil
                lastQuadControl = nil
            case UInt8(ascii: "v"):
                guard let y = reader.number() else { return nil }
                current = Point2(current.x, relative ? current.y + y : y)
                commands.append(.line(current))
                lastCubicControl = nil
                lastQuadControl = nil
            case UInt8(ascii: "c"):
                guard let c1 = point(), let c2 = point(), let to = point() else { return nil }
                commands.append(.cubic(control1: c1, control2: c2, to: to))
                current = to
                lastCubicControl = c2
                lastQuadControl = nil
            case UInt8(ascii: "s"):
                guard let c2 = point(), let to = point() else { return nil }
                let c1 = lastCubicControl.map { Point2(2 * current.x - $0.x, 2 * current.y - $0.y) } ?? current
                commands.append(.cubic(control1: c1, control2: c2, to: to))
                current = to
                lastCubicControl = c2
                lastQuadControl = nil
            case UInt8(ascii: "q"):
                guard let control = point(), let to = point() else { return nil }
                commands.append(.quad(control: control, to: to))
                current = to
                lastQuadControl = control
                lastCubicControl = nil
            case UInt8(ascii: "t"):
                guard let to = point() else { return nil }
                let control = lastQuadControl.map { Point2(2 * current.x - $0.x, 2 * current.y - $0.y) } ?? current
                commands.append(.quad(control: control, to: to))
                current = to
                lastQuadControl = control
                lastCubicControl = nil
            case UInt8(ascii: "a"):
                guard let rx = reader.number(), let ry = reader.number(), let rotation = reader.number(),
                      let large = reader.flag(), let sweep = reader.flag(), let to = point() else { return nil }
                commands.append(contentsOf: arc(from: current, to: to, rx: rx, ry: ry, rotation: rotation, large: large, sweep: sweep))
                current = to
                lastCubicControl = nil
                lastQuadControl = nil
            default:
                return nil
            }
        }
        return commands
    }

    /// Endpoint arc to cubic curves, following the SVG spec's implementation notes (F.6.5 and F.6.6).
    static func arc(from start: Point2, to end: Point2, rx: Double, ry: Double, rotation: Double, large: Bool, sweep: Bool) -> [PathCommand] {
        if start == end { return [] }
        var rx = abs(rx)
        var ry = abs(ry)
        if rx == 0 || ry == 0 { return [.line(end)] }
        let phi = rotation * .pi / 180
        let cosPhi = cos(phi)
        let sinPhi = sin(phi)
        let dx = (start.x - end.x) / 2
        let dy = (start.y - end.y) / 2
        let x1 = cosPhi * dx + sinPhi * dy
        let y1 = -sinPhi * dx + cosPhi * dy
        let lambda = (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry)
        if lambda > 1 {
            rx *= lambda.squareRoot()
            ry *= lambda.squareRoot()
        }
        let numerator = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1
        let denominator = rx * rx * y1 * y1 + ry * ry * x1 * x1
        var factor = (max(0, numerator) / denominator).squareRoot()
        if large == sweep { factor = -factor }
        let cxPrime = factor * rx * y1 / ry
        let cyPrime = -factor * ry * x1 / rx
        let cx = cosPhi * cxPrime - sinPhi * cyPrime + (start.x + end.x) / 2
        let cy = sinPhi * cxPrime + cosPhi * cyPrime + (start.y + end.y) / 2

        func angle(_ ux: Double, _ uy: Double, _ vx: Double, _ vy: Double) -> Double {
            let value = atan2(ux * vy - uy * vx, ux * vx + uy * vy)
            return value
        }
        let theta1 = angle(1, 0, (x1 - cxPrime) / rx, (y1 - cyPrime) / ry)
        var delta = angle((x1 - cxPrime) / rx, (y1 - cyPrime) / ry, (-x1 - cxPrime) / rx, (-y1 - cyPrime) / ry)
        if !sweep && delta > 0 { delta -= 2 * .pi }
        if sweep && delta < 0 { delta += 2 * .pi }

        let segments = max(1, Int((abs(delta) / (.pi / 2)).rounded(.up)))
        let step = delta / Double(segments)
        let k = 4.0 / 3.0 * tan(step / 4)
        func onEllipse(_ t: Double) -> Point2 {
            let x = rx * cos(t)
            let y = ry * sin(t)
            return Point2(cosPhi * x - sinPhi * y + cx, sinPhi * x + cosPhi * y + cy)
        }
        func derivative(_ t: Double) -> Point2 {
            let x = -rx * sin(t)
            let y = ry * cos(t)
            return Point2(cosPhi * x - sinPhi * y, sinPhi * x + cosPhi * y)
        }
        var commands: [PathCommand] = []
        var t = theta1
        for index in 0..<segments {
            let next = t + step
            let p0 = onEllipse(t)
            let p3 = index == segments - 1 ? end : onEllipse(next)
            let d0 = derivative(t)
            let d1 = derivative(next)
            commands.append(.cubic(
                control1: Point2(p0.x + k * d0.x, p0.y + k * d0.y),
                control2: Point2(p3.x - k * d1.x, p3.y - k * d1.y),
                to: p3
            ))
            t = next
        }
        return commands
    }

    private struct Reader {
        let bytes: [UInt8]
        var index = 0

        init(_ bytes: [UInt8]) {
            self.bytes = bytes
        }

        var atEnd: Bool { index >= bytes.count }

        mutating func skipSeparators() {
            while index < bytes.count, [32, 9, 10, 13, 44].contains(bytes[index]) { index += 1 }
        }

        /// A command letter, if one is next.
        mutating func letter() -> UInt8? {
            guard index < bytes.count else { return nil }
            let byte = bytes[index]
            guard "MmZzLlHhVvCcSsQqTtAa".utf8.contains(byte) else { return nil }
            index += 1
            return byte
        }

        /// An arc flag: a single 0 or 1, which may be written with no separator after it.
        mutating func flag() -> Bool? {
            skipSeparators()
            guard index < bytes.count else { return nil }
            switch bytes[index] {
            case UInt8(ascii: "0"): index += 1; return false
            case UInt8(ascii: "1"): index += 1; return true
            default: return nil
            }
        }

        mutating func number() -> Double? {
            skipSeparators()
            let start = index
            if index < bytes.count, bytes[index] == UInt8(ascii: "-") || bytes[index] == UInt8(ascii: "+") { index += 1 }
            var digits = 0
            var seenDot = false
            while index < bytes.count {
                let byte = bytes[index]
                if (48...57).contains(byte) {
                    digits += 1
                } else if byte == UInt8(ascii: "."), !seenDot {
                    seenDot = true
                } else {
                    break
                }
                index += 1
            }
            guard digits > 0 else {
                index = start
                return nil
            }
            if index < bytes.count, bytes[index] == UInt8(ascii: "e") || bytes[index] == UInt8(ascii: "E") {
                let mark = index
                index += 1
                if index < bytes.count, bytes[index] == UInt8(ascii: "-") || bytes[index] == UInt8(ascii: "+") { index += 1 }
                var exponentDigits = 0
                while index < bytes.count, (48...57).contains(bytes[index]) {
                    index += 1
                    exponentDigits += 1
                }
                if exponentDigits == 0 { index = mark }
            }
            return Double(String(decoding: bytes[start..<index], as: UTF8.self))
        }
    }
}
