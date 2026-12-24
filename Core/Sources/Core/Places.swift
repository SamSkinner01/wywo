import Foundation

/// Penny, Walt or Dot.
public enum Traveler: String, Hashable, Sendable, Codable, CaseIterable {
    /// Penny, a small envelope with legs.
    case penny
    /// Walt, a pigeon.
    case walt
    /// Dot, a snail.
    case dot
}

/// One place from `places.json`. Read-only data that ships with the app.
public struct Place: Hashable, Sendable, Codable, Identifiable {
    /// Where a fact comes from.
    public struct Source: Hashable, Sendable, Codable {
        /// A short name for the source, such as "Commons".
        public let label: String
        /// The source's web address.
        public let url: String
    }

    /// Details of a place's photo: its title, page, photographer and license.
    public struct Photo: Hashable, Sendable, Codable {
        /// The photo's title, such as "Lighthouse at night".
        public let title: String
        /// The web page the photo comes from.
        public let pageUrl: String
        /// Who took it.
        public let photographer: String
        /// Its license, such as "Public domain".
        public let license: String
    }

    /// The written letters from a place, one per traveler. Any may be missing.
    ///
    /// ``Place/letter(from:)`` treats a blank one as missing too.
    public struct Letters: Hashable, Sendable, Codable {
        /// Penny's letter.
        public let penny: String?
        /// Walt's letter.
        public let walt: String?
        /// Dot's letter.
        public let dot: String?
    }

    /// The place's ID, such as "cape-hatteras": lowercase letters, digits and hyphens.
    public let id: String
    /// The place's name, such as "Cape Hatteras".
    public let name: String
    /// The place's country, such as "USA".
    public let country: String
    /// The entry's status in `places.json`.
    ///
    /// "ready", "check_photo" or "incomplete". Only ready places may appear.
    public let status: String
    /// Which stamp drawing to use, such as "light" or "book".
    public let drawing: String
    /// The place's one checked fact, which letters are built on.
    public let fact: String
    /// Where the fact comes from, if given.
    public let factSource: Source?
    /// Details of the place's photo, if it has one.
    public let photo: Photo?
    /// The travelers' written letters from here.
    public let letters: Letters

    /// True if the place may appear: its status is "ready" and it passes ``Place/isWellFormed``.
    public var isReady: Bool { status == "ready" && isWellFormed }

    /// The written letter from a traveler, if there is one.
    public func letter(from traveler: Traveler) -> String? {
        let text: String? = switch traveler {
        case .penny: letters.penny
        case .walt: letters.walt
        case .dot: letters.dot
        }
        guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return text
    }

    /// Length and content checks. Data ships with the app, but a bad edit shouldn't reach the screen.
    public var isWellFormed: Bool {
        let id = id.unicodeScalars
        guard (1...40).contains(id.count),
              id.allSatisfy({ CharacterSet.lowercaseLetters.contains($0) || CharacterSet.decimalDigits.contains($0) || $0 == "-" })
        else { return false }
        guard (1...40).contains(name.count), (1...40).contains(country.count), (1...200).contains(fact.count) else { return false }
        return [letters.penny, letters.walt, letters.dot].allSatisfy { ($0?.count ?? 0) <= 280 }
    }
}

/// The places that ship with the app, from `places.json`.
public struct PlaceCatalog: Sendable {
    /// Every place, ready or not, in file order.
    public let places: [Place]

    private struct File: Decodable {
        let version: Int
        let places: [Entry]
    }

    /// One place that doesn't decode (an unfinished entry with a missing fact, say) is skipped,
    /// not the whole file.
    private struct Entry: Decodable {
        let place: Place?

        init(from decoder: any Decoder) throws {
            place = try? Place(from: decoder)
        }
    }

    /// A catalog of exactly these places.
    public init(places: [Place]) {
        self.places = places
    }

    /// Reads `places.json`. Duplicate IDs keep the first.
    ///
    /// An entry that doesn't decode is skipped. Throws only if the file as a whole doesn't decode.
    public init(json: Data) throws {
        let file = try JSONDecoder().decode(File.self, from: json)
        var seen: Set<String> = []
        places = file.places.compactMap(\.place).filter { seen.insert($0.id).inserted }
    }

    /// The places that may appear, in file order.
    public var ready: [Place] { places.filter(\.isReady) }

    /// The place with this ID, ready or not.
    public func place(_ id: String) -> Place? {
        places.first { $0.id == id }
    }
}

/// Which place each earned day brings back.
public struct PlaceVisit: Hashable, Sendable, Codable {
    /// Whether a visit is a new place, the return visit or an everyday stamp.
    public enum Kind: String, Hashable, Sendable, Codable {
        /// A new place from the user's order.
        case place
        /// The one place that returns, once, on day 100.
        case returnVisit
        /// After the places run out: a café, a park bench or a post office.
        case everyday
    }

    /// The earned day.
    public let day: DayKey
    /// A place ID, or one of ``Itinerary/everyday`` for everyday stamps.
    public let placeID: String
    /// What sort of visit it is.
    public let kind: Kind
    /// Which earned day this is, counting from 1.
    public let number: Int

    /// A visit with these parts.
    public init(day: DayKey, placeID: String, kind: Kind, number: Int) {
        self.day = day
        self.placeID = placeID
        self.kind = kind
        self.number = number
    }
}

/// Which place each earned day brings back, in the user's own shuffled order.
public enum Itinerary {
    /// The earned day, counting from 1, that brings the return visit.
    public static let returnVisitNumber = 100
    /// The everyday stamps' IDs, in the order they take turns.
    public static let everyday = ["cafe", "park-bench", "post-office"]

    /// The saved order with any new place IDs added at the end, shuffled with `seed`.
    /// Places already in the order never move, so the order is made once and kept.
    ///
    /// - Parameters:
    ///   - order: the saved order, empty the first time.
    ///   - ids: the place IDs the order should hold, such as every ready place.
    ///   - seed: the user's seed.
    public static func extend(_ order: [String], with ids: [String], seed: UInt64) -> [String] {
        var known = Set(order)
        let fresh = ids.filter { known.insert($0).inserted }
        guard !fresh.isEmpty else { return order }
        // Seed each batch differently, so a later batch isn't shuffled the same way as the first.
        return order + Seeded.shuffled(fresh.sorted(), seed: seed &+ UInt64(order.count))
    }

    /// What the next earned day brings back, given the visits so far.
    ///
    /// Every ready place is used once, in the user's order. Day 100 returns to the first place, once.
    /// After that, everyday stamps take turns; the app says more places are coming.
    public static func nextVisit(for day: DayKey, order: [String], ready: Set<String>, visits: [PlaceVisit]) -> PlaceVisit {
        let number = visits.count + 1
        if number == returnVisitNumber,
           !visits.contains(where: { $0.kind == .returnVisit }),
           let first = visits.sorted(by: { $0.number < $1.number }).first(where: { $0.kind == .place }) {
            return PlaceVisit(day: day, placeID: first.placeID, kind: .returnVisit, number: number)
        }
        let used = Set(visits.filter { $0.kind == .place }.map(\.placeID))
        if let next = order.first(where: { ready.contains($0) && !used.contains($0) }) {
            return PlaceVisit(day: day, placeID: next, kind: .place, number: number)
        }
        let everydayCount = visits.filter { $0.kind == .everyday }.count
        return PlaceVisit(day: day, placeID: everyday[everydayCount % everyday.count], kind: .everyday, number: number)
    }

    /// The next `count` places in the user's order that haven't been visited yet, soonest first.
    /// Letters for them are written ahead.
    public static func upcoming(order: [String], ready: Set<String>, visits: [PlaceVisit], count: Int) -> [String] {
        let used = Set(visits.filter { $0.kind == .place }.map(\.placeID))
        return Array(order.filter { ready.contains($0) && !used.contains($0) }.prefix(count))
    }

    /// Visits for earned days that don't have one yet, oldest first. A place, once assigned, never changes.
    public static func assign(earned: [DayKey], order: [String], ready: Set<String>, visits: [PlaceVisit]) -> [PlaceVisit] {
        var all = visits
        let visited = Set(visits.map(\.day))
        var added: [PlaceVisit] = []
        for day in Set(earned).subtracting(visited).sorted() {
            let visit = nextVisit(for: day, order: order, ready: ready, visits: all)
            all.append(visit)
            added.append(visit)
        }
        return added
    }

    /// One visit per day. If two were saved for the same day (two processes at once), the lower number wins.
    public static func resolve(_ visits: [PlaceVisit]) -> [PlaceVisit] {
        var byDay: [DayKey: PlaceVisit] = [:]
        for visit in visits where visit.day.isValid {
            if let current = byDay[visit.day], current.number <= visit.number { continue }
            byDay[visit.day] = visit
        }
        return byDay.values.sorted { ($0.number, $0.day) < ($1.number, $1.day) }
    }
}
