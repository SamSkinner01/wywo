import Core
import Foundation

/// What the travelers say. Place letters come from `places.json`; every other line is here.
/// Lines marked DRAFT aren't in the designs or the places sheet, and wait for the supervisor.
enum Letters {
    /// A traveler's name: "Penny", "Walt" or "Dot".
    static func name(_ traveler: Traveler) -> String {
        switch traveler {
        case .penny: String(localized: "Penny")
        case .walt: String(localized: "Walt")
        case .dot: String(localized: "Dot")
        }
    }

    /// "Penny the envelope", for settings and letters.
    static func fullName(_ traveler: Traveler) -> String {
        switch traveler {
        case .penny: String(localized: "Penny the envelope")
        case .walt: String(localized: "Walt the pigeon")
        case .dot: String(localized: "Dot the snail")
        }
    }

    /// A traveler's line on "Who goes out when you do?"
    static func blurb(_ traveler: Traveler) -> String {
        switch traveler {
        case .penny: String(localized: "Goes far. Counts every step. Will tell you the number.")
        case .walt: String(localized: "Knows a shortcut. It always goes past the bakery.")
        case .dot: String(localized: "Left yesterday. Nearly at the gate. Having a lovely time.")
        }
    }

    // MARK: Return letters

    /// The written letter for the day's first finished trip: the place's own letter from this traveler, or a line
    /// for a return visit or an everyday stamp.
    ///
    /// A place without a letter from this traveler gets a draft line that names it. A place that isn't in the
    /// catalog gets ``Letters/laterLine(_:)``.
    static func letter(for visit: PlaceVisit, place: Place?, traveler: Traveler) -> String {
        switch visit.kind {
        case .place:
            guard let place else { return laterLine(traveler) }
            return place.letter(from: traveler) ?? noLetterYet(place, traveler: traveler)
        case .returnVisit:
            return returnVisit(place?.name ?? "", traveler: traveler)
        case .everyday:
            return everyday(visit.placeID, traveler: traveler)
        }
    }

    /// DRAFT: Walt and Dot have no written letter yet for most places. They mention the place by name only,
    /// so no fact is invented.
    private static func noLetterYet(_ place: Place, traveler: Traveler) -> String {
        switch traveler {
        case .penny: String(localized: "I made it to \(place.name). I'll write more next time.")
        case .walt: String(localized: "Made it to \(place.name). Found the bakery first. Priorities.")
        case .dot: String(localized: "I'm on my way to \(place.name). Slowly. It's going well.")
        }
    }

    /// DRAFT: the return visit on day 100.
    private static func returnVisit(_ placeName: String, traveler: Traveler) -> String {
        switch traveler {
        case .penny: String(localized: "I went back to \(placeName), where we started. That was 100 trips ago. I counted.")
        case .walt: String(localized: "Back at \(placeName), where we started. Same bakery. Still good.")
        case .dot: String(localized: "I'm back at \(placeName). It was our first place. I took the long way. All my ways are long.")
        }
    }

    /// DRAFT: after the places run out.
    private static func everyday(_ id: String, traveler: Traveler) -> String {
        let place = everydayName(id)
        return switch traveler {
        case .penny: String(localized: "I sat in a \(place) and counted the people. More places are coming soon.")
        case .walt: String(localized: "Stopped at a \(place). It was near a bakery. More places are coming soon.")
        case .dot: String(localized: "I found a nice \(place). I might stay a while. More places are coming soon.")
        }
    }

    /// What an everyday stamp's place is called: café, park bench, or post office for any other ID.
    static func everydayName(_ id: String) -> String {
        switch id {
        case "cafe": String(localized: "café")
        case "park-bench": String(localized: "park bench")
        default: String(localized: "post office")
        }
    }

    /// The stamp drawing for an everyday place, by its ID. See ``Drawings/icons``.
    static func everydayDrawing(_ id: String) -> String {
        switch id {
        case "cafe": "cup"
        case "park-bench": "bench"
        default: "post"
        }
    }

    /// DRAFT: a later trip on a day that's already earned.
    static func laterLine(_ traveler: Traveler) -> String {
        switch traveler {
        case .penny: String(localized: "Out again. I'm keeping count.")
        case .walt: String(localized: "Another trip, another bakery.")
        case .dot: String(localized: "Still out here. Still lovely.")
        }
    }

    /// DRAFT: a trip ended early. Kind, never guilty.
    static func earlyLine(_ traveler: Traveler) -> String {
        switch traveler {
        case .penny: String(localized: "Home early. Every minute out still counts.")
        case .walt: String(localized: "Back early. The bakery will be there next time.")
        case .dot: String(localized: "A short trip is still a trip. I liked it.")
        }
    }

    /// "Did you get to…?" Asked on every third earned day, about one of the goals, if there are any.
    /// Never asked after an early return.
    static func question(goal: String?, dayNumber: Int) -> String? {
        guard let goal, !goal.isEmpty, dayNumber % 3 == 1 else { return nil }
        return String(localized: "Did you get to \(goal)?")
    }

    // MARK: Stamps

    /// The line under a stamp still to press: who brought it back, and from where.
    static func stampWaiting(_ traveler: Traveler, from placeName: String) -> String {
        String(localized: "\(name(traveler)) brought this one back from \(placeName).")
    }

    /// "That makes twelve." Spelled out in the user's language.
    static func stampDone(count: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .spellOut
        let spelled = formatter.string(from: NSNumber(value: count)) ?? count.formatted()
        return String(localized: "That makes \(spelled).")
    }

    /// The traveler's 12:01 stamp, shown the next time the app opens.
    static func travelerStamped(_ traveler: Traveler) -> String {
        switch traveler {
        case .penny: String(localized: "I waited until 12:01. Then I used my whole body. Today's stamp is yours.")
        // DRAFT
        case .walt: String(localized: "I waited until 12:01, then sat on it. Today's stamp is yours.")
        case .dot: String(localized: "I started at 12:01 and finished a bit later. Today's stamp is yours.")
        }
    }

    // MARK: Notices

    /// The morning notice's title: who stamped yesterday.
    static func noticeTitle(_ traveler: Traveler) -> String {
        String(localized: "\(name(traveler)) stamped yesterday")
    }

    /// The morning notice's text, with the streak in days.
    static func noticeBody(_ traveler: Traveler, streak: Int) -> String {
        switch traveler {
        case .penny: String(AttributedString(localized: "You fell asleep, so I did it. It's a bit crooked. That's ^[\(streak) day](inflect: true).").characters)
        // DRAFT
        case .walt: String(AttributedString(localized: "You weren't around, so I did it. Bit crooked. That's ^[\(streak) day](inflect: true).").characters)
        case .dot: String(AttributedString(localized: "I did it for you, slowly. It's a bit crooked. That's ^[\(streak) day](inflect: true).").characters)
        }
    }
}
