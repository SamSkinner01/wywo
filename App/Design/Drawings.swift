import Core
import SwiftUI

/// The designs' drawings, copied from their SVG. Coordinates are each drawing's viewBox.
enum Drawings {
    // MARK: Travelers (196 × 146)

    /// A traveler's drawing.
    static func traveler(_ traveler: Traveler) -> VectorDrawing {
        switch traveler {
        case .penny: penny
        case .walt: walt
        case .dot: dot
        }
    }

    /// Penny the envelope.
    static let penny = VectorDrawing(width: 196, height: 146, shapes: [
        .path("M62 104L50 132H38M98 104L112 128L124 124", stroke: .ink, width: 5),
        VectorShape.rect(24, 26, 112, 78, radius: 6, fill: .white, stroke: .ink, lineWidth: 5).rotated(-4, around: 80, 65),
        .path("M24 34L82 68L132 26M134 72L158 86", stroke: .ink, width: 5),
        .rect(142, 88, 40, 30, radius: 4, fill: .stampRed, stroke: .ink, lineWidth: 5),
        .path("M154 88V80H170V88", stroke: .ink, width: 5),
        .circle(68, 80, 4.5, fill: .ink),
        .circle(96, 78, 4.5, fill: .ink),
        .path("M76 88Q83 94 90 87", stroke: .ink, width: 4),
    ])

    /// Walt the pigeon.
    static let walt = VectorDrawing(width: 196, height: 146, shapes: [
        .path("M84 122V140H98M108 122V140H122", stroke: .ink, width: 5),
        .path("M14 112L46 84C54 64 78 58 100 62C106 36 122 24 140 26C158 28 166 44 162 60C156 78 158 88 150 102C140 120 118 126 92 124C72 122 58 112 14 112Z", fill: .white, stroke: .ink, width: 5),
        .path("M162 46L184 54L161 60Z", fill: .stampRed, stroke: .ink, width: 5),
        .path("M52 90C76 72 108 76 118 90C106 110 78 112 52 90Z", fill: .ink, stroke: .ink, width: 5),
        .path("M118 28Q136 2 158 26Z", fill: .stampRed, stroke: .ink, width: 5),
        .path("M112 29H170", stroke: .ink, width: 5),
        .circle(144, 46, 4.5, fill: .ink),
    ])

    /// Dot the snail.
    static let dot = VectorDrawing(width: 196, height: 146, shapes: [
        .path("M160 88L154 56M172 88L182 58", stroke: .ink, width: 5),
        .path("M12 136C26 134 28 118 44 116H128C146 116 150 102 150 92C152 80 180 78 182 94C186 118 178 136 156 136Z", fill: .white, stroke: .ink, width: 5),
        .circle(86, 76, 46, fill: .stampRed, stroke: .ink, width: 5),
        .path("M86 76C86 68 98 68 98 78C98 92 74 92 74 74C74 54 110 54 110 80C110 106 62 106 62 74", stroke: .white, width: 5),
        .path("M160 106Q167 112 174 105", stroke: .ink, width: 4),
        .circle(154, 54, 6.5, fill: .ink),
        .circle(182, 56, 6.5, fill: .ink),
    ])

    // MARK: Stamp parts (100 × 100), from design/Maker.dc.html

    /// Round, box, hexagon, oval, arch, ticket.
    static let frames = [
        "M50 4a46 46 0 1 0 .01 0Z",
        "M9 9H91V91H9Z",
        "M27 6H73L97 50L73 94H27L3 50Z",
        "M50 10C80 10 98 27 98 50S80 90 50 90S2 73 2 50S20 10 50 10Z",
        "M9 94V47A41 41 0 0 1 91 47V94Z",
        "M20 7H80Q80 20 93 20V80Q80 80 80 93H20Q20 80 7 80V20Q20 20 20 7Z",
    ]

    /// None, a rule, a dotted rule, a dotted ring, dashes. Each with its dash pattern.
    static let details: [(path: String, dash: [CGFloat])] = [
        ("", []),
        ("M27 56.5H73", []),
        ("M27 57H73", [1, 4]),
        ("M50 19a21 21 0 1 0 .01 0Z", [1, 4]),
        ("M27 24H37M63 20H75M69 25H79", []),
    ]

    /// The stamp drawings named in `places.json`, plus three for everyday stamps.
    static let icons: [String: String] = [
        "light": "M44 58L46.5 34H53.5L56 58ZM45.5 34V26H54.5V34ZM44 26L50 19L56 26ZM45.5 45H54.7M60 28L70 25M60 33L70 36M40 28L30 25M40 33L30 36",
        "peak": "M25 58L42 28L52 45L60 34L75 58ZM36 39L42 43L47.5 37",
        "steps": "M27 58V52H37V45H47V38H57V31H73V58ZM60 31V21H70V31",
        "book": "M50 34Q40 26 27 30V55Q40 51 50 58Q60 51 73 55V30Q60 26 50 34ZM50 34V58",
        "boat": "M28 49H72L64 59H36ZM50 49V22L66 44H50M45 28L35 44H45",
        "desert": "M24 58Q38 34 52 50Q62 38 76 58ZM66 22a6 6 0 1 0 .01 0Z",
        "bridge": "M24 44H76V50H70Q68 34 50 34M24 50H30Q32 58 32 58M70 50V58M30 50Q32 34 50 34M24 44Q50 24 76 44",
        "palm": "M49 56Q47 40 52 31M52 31Q41 25 35 34M52 31Q62 24 69 34M52 31Q48 21 38 22M52 31Q56 21 66 22M29 59Q50 49 71 59Z",
        "train": "M35 25H65V53H35ZM35 40H65M50 25V40M42 53L36 60M58 53L64 60M41 47H43M57 47H59",
        "forest": "M37 59V52H26L37 28L48 52H37M62 59V52H51L62 22L74 52H62",
        "night": "M55 23a18 18 0 1 0 11 27a15 15 0 0 1-11-27ZM69 26V34M65 30H73",
        "polar": "M50 20V58M33 29L67 49M67 29L33 49M44 23L50 29L56 23M44 55L50 49L56 55",
        "stones": "M26 58V44L33 40L40 44V58ZM40 58V33L47 29L54 33V58ZM54 58V39L61 35L68 39V58ZM68 58V49L74 46V58Z",
        "cup": "M33 36H61V49A10 10 0 0 1 51 59H43A10 10 0 0 1 33 49ZM61 40H68V50H61M42 29V22M52 29V22",
        // Not in the designs: drawn for the everyday stamps in the same style.
        "bench": "M28 30H72M28 38H72M32 30V46M68 30V46M24 46H76M30 46V58M70 46V58",
        "post": "M36 58V34A14 14 0 0 1 64 34V58ZM42 38H58M36 48H64",
    ]

    /// A stamp drawing's path data, by name. An unknown name gets the `light` drawing.
    static func icon(for drawing: String) -> String {
        icons[drawing] ?? icons["light"]!
    }

    // MARK: Scenes

    /// The top of "Penny's out": sun, sea, a coast path, the place she's heading to, and the traveler.
    static func outScene(traveler: Traveler, landmark: String) -> VectorDrawing {
        var shapes: [VectorShape] = [
            .circle(112, 138, 62, fill: .stampRed),
            .rect(0, 222, 390, 188, fill: .ink),
            .path("M20 250h70M110 246h40M30 278h44", stroke: .sun, width: 5),
            .path("M390 206C330 204 300 232 262 262C200 306 90 318 0 340V410H390Z", fill: .paper),
        ]
        if landmark == "light" {
            shapes += [
                .path("M296 224L306 104H342L352 224Z", fill: .paper, stroke: .ink, width: 5),
                .path("M303 144H345L348 178H300Z", fill: .stampRed),
                .path("M306 104V78H342V104Z", fill: .sun, stroke: .ink, width: 5, rounded: false),
                .path("M300 78L324 56L348 78Z", fill: .ink),
                .path("M300 88L214 66M300 96L214 108", stroke: .paper, width: 6),
            ]
        } else {
            // Other places: their stamp drawing, large, standing on the headland.
            shapes.append(VectorShape.path(icon(for: landmark), fill: .paper, stroke: .ink, width: 2.4).placed(at: 200, 40, scale: 2.5))
        }
        shapes += Drawings.traveler(traveler).placed(at: 88, 240)
        return VectorDrawing(width: 390, height: 410, shapes: shapes)
    }

    /// A phone held up to a round tag beside a front door. From design/Scan.dc.html.
    static func tagScene(traveler: Traveler) -> VectorDrawing {
        var shapes: [VectorShape] = [
            .path("M20 290V24H158V290Z", fill: .stampRed, stroke: .paper, width: 6),
            .path("M42 48H136V130H42ZM42 156H136V268H42Z", stroke: .paper, width: 5),
            .circle(142, 146, 8, fill: .sun),
            .path("M4 290H338", stroke: .paper, width: 6),
            .circle(212, 128, 32, fill: .sun),
        ]
        shapes += Drawings.traveler(traveler).placed(at: 188, 108, scale: 0.25)
        shapes += [
            .path("M252 108Q264 128 252 148M268 98Q286 128 268 158", stroke: .sun, width: 6),
            VectorShape.rect(272, 124, 58, 112, radius: 9, fill: .white, stroke: .ink, lineWidth: 5).rotated(14, around: 300, 190),
            VectorShape.path("M291 224H311", stroke: .ink, width: 5).rotated(14, around: 300, 190),
        ]
        return VectorDrawing(width: 342, height: 300, shapes: shapes)
    }

    /// A camera frame around a QR code. From design/Scan.dc.html.
    static let codeScene = VectorDrawing(width: 342, height: 300, shapes: [
        .rect(71, 50, 200, 200, radius: 4, fill: .white),
        VectorShape.path("M0 0h84v84h-84zM12 12v60h60v-60zM24 24h36v36h-36z", fill: .ink, evenOdd: true).placed(at: 87, 66, scale: 0.6667),
        VectorShape.path("M168 0h84v84h-84zM180 12v60h60v-60zM192 24h36v36h-36z", fill: .ink, evenOdd: true).placed(at: 87, 66, scale: 0.6667),
        VectorShape.path("M0 168h84v84h-84zM12 180v60h60v-60zM24 192h36v36h-36z", fill: .ink, evenOdd: true).placed(at: 87, 66, scale: 0.6667),
        VectorShape.path("M96 96h12v12h-12zM120 108h12v12h-12zM144 96h12v12h-12zM108 132h12v12h-12zM132 120h12v12h-12zM156 144h12v12h-12zM180 120h12v12h-12zM204 132h12v12h-12zM228 108h12v12h-12zM96 180h12v12h-12zM120 204h12v12h-12zM144 168h12v12h-12zM168 192h12v12h-12zM192 216h12v12h-12zM216 180h12v12h-12zM240 228h12v12h-12zM108 228h12v12h-12zM132 156h12v12h-12zM228 156h12v12h-12zM96 120h12v12h-12zM120 0h12v12h-12zM108 24h12v12h-12zM132 48h12v12h-12zM96 72h12v12h-12zM144 12h12v12h-12zM12 96h12v12h-12zM36 120h12v12h-12zM60 108h12v12h-12zM24 132h12v12h-12zM48 144h12v12h-12zM72 96h12v12h-12z", fill: .ink).placed(at: 87, 66, scale: 0.6667),
        .path("M46 80V26H100M242 26H296V80M296 220V274H242M100 274H46V220", stroke: .sun, width: 7),
    ])
}
