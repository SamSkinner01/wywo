import Foundation

/// Penny, Walt or Dot.
public enum Traveler: String, Hashable, Sendable, Codable, CaseIterable {
    case penny
    case walt
    case dot
}

/// One place from `places.json`. Read-only data that ships with the app.
public struct Place: Hashable, Sendable, Codable, Identifiable {
    public struct Source: Hashable, Sendable, Codable {
        public let label: String
        public let url: String
    }

    public struct Photo: Hashable, Sendable, Codable {
        public let title: String
        public let pageUrl: String
        public let photographer: String
        public let license: String
    }

    public struct Letters: Hashable, Sendable, Codable {
        public let penny: String?
        public let walt: String?
        public let dot: String?
    }

    public let id: String
    public let name: String
    public let country: String
    /// "ready", "check_photo" or "incomplete". Only ready places may appear.
    public let status: String
    /// Which stamp drawing to use, such as "light" or "book".
    public let drawing: String
    public let fact: String
    public let factSource: Source?
    public let photo: Photo?
    public let letters: Letters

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

public struct PlaceCatalog: Sendable {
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

    public init(places: [Place]) {
        self.places = places
    }

    /// Reads `places.json`. Duplicate IDs keep the first.
    public init(json: Data) throws {
        let file = try JSONDecoder().decode(File.self, from: json)
        var seen: Set<String> = []
        places = file.places.compactMap(\.place).filter { seen.insert($0.id).inserted }
    }

    public var ready: [Place] { places.filter(\.isReady) }

    public func place(_ id: String) -> Place? {
        places.first { $0.id == id }
    }
}

/// Which place each earned day brings back.
public struct PlaceVisit: Hashable, Sendable, Codable {
    public enum Kind: String, Hashable, Sendable, Codable {
        /// A new place from the user's order.
        case place
        /// The one place that returns, once, on day 100.
        case returnVisit
        /// After the places run out: a café, a park bench or a post office.
        case everyday
    }

    public let day: DayKey
    /// A place ID, or one of `Itinerary.everyday` for everyday stamps.
    public let placeID: String
    public let kind: Kind
    /// Which earned day this is, counting from 1.
    public let number: Int

    public init(day: DayKey, placeID: String, kind: Kind, number: Int) {
        self.day = day
        self.placeID = placeID
        self.kind = kind
        self.number = number
    }
}

public enum Itinerary {
    public static let returnVisitNumber = 100
    public static let everyday = ["cafe", "park-bench", "post-office"]

    /// The saved order with any new place IDs added at the end, shuffled with `seed`.
    /// Places already in the order never move, so the order is made once and kept.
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
