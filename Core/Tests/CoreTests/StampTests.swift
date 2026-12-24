import Foundation
import Testing
@testable import Core

@Suite("Stamps")
struct StampTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    func day(_ number: Int) -> DayKey { DayKey(year: 2026, month: 12, day: number) }

    @Test func userCanStampAnEarnedDayUntilItIsOver() {
        let earned: Set<DayKey> = [day(22), day(23)]
        #expect(Stamping.canStamp(day(23), earned: earned, stamps: [:], today: day(23)))
        #expect(!Stamping.canStamp(day(22), earned: earned, stamps: [:], today: day(23)))
        #expect(!Stamping.canStamp(day(21), earned: earned, stamps: [:], today: day(23)))
        let stamped = [day(23): StampRecord(day: day(23), by: .user, at: now)]
        #expect(!Stamping.canStamp(day(23), earned: earned, stamps: stamped, today: day(23)))
    }

    @Test func travelerStampsEveryUnstampedDayBeforeToday() {
        let earned = [day(13), day(14), day(16), day(23)]
        let stamps = [day(14): StampRecord(day: day(14), by: .user, at: now)]
        let added = Stamping.catchUp(earned: earned, stamps: stamps, today: day(23), stampForMe: true, now: now)
        #expect(added.map(\.day) == [day(13), day(16)])
        #expect(added.allSatisfy { $0.by == .traveler })
    }

    @Test func withStampForMeOffDaysStayBlank() {
        let added = Stamping.catchUp(earned: [day(22)], stamps: [:], today: day(23), stampForMe: false, now: now)
        #expect(added == [StampRecord(day: day(22), by: .blank, at: now)])
        // Turning it back on later doesn't stamp the blank day.
        let resolved = Stamping.resolve(added)
        #expect(Stamping.catchUp(earned: [day(22)], stamps: resolved, today: day(24), stampForMe: true, now: now).isEmpty)
    }

    @Test func userStampWinsOverARecordWrittenAtTheSameTime() {
        let traveler = StampRecord(day: day(22), by: .traveler, at: now)
        let user = StampRecord(day: day(22), by: .user, at: now.addingTimeInterval(5))
        #expect(Stamping.resolve([traveler, user])[day(22)] == user)
        #expect(Stamping.resolve([user, traveler])[day(22)] == user)
        let bad = StampRecord(day: DayKey(year: 2026, month: 2, day: 31), by: .user, at: now)
        #expect(Stamping.resolve([bad]).isEmpty)
    }

    @Test func aStampAlwaysLooksTheSame() {
        let a = StampDesign.make(placeID: "cape-hatteras", userSeed: 42)
        #expect(StampDesign.make(placeID: "cape-hatteras", userSeed: 42) == a)
        #expect(a.ink != .yellow || a.solid)
        #expect((-StampDesign.maximumTurn...StampDesign.maximumTurn).contains(a.turn))
    }

    @Test func stampPartsVaryAcrossPlacesAndUsers() {
        let designs = (0..<200).map { StampDesign.make(placeID: "place-\($0)", userSeed: 7) }
        #expect(Set(designs.map(\.frame)) == Set(0..<StampDesign.frameCount))
        #expect(Set(designs.map(\.detail)) == Set(0..<StampDesign.detailCount))
        #expect(Set(designs.map(\.ink)) == Set(StampDesign.Ink.allCases))
        #expect(Set(designs.map(\.turn)).count > 10)
        let otherUser = (0..<200).map { StampDesign.make(placeID: "place-\($0)", userSeed: 8) }
        #expect(designs != otherUser)
    }

    @Test func shufflingIsStable() {
        let items = Array(0..<30)
        let once = Seeded.shuffled(items, seed: 99)
        #expect(Seeded.shuffled(items, seed: 99) == once)
        #expect(Set(once) == Set(items))
        #expect(once != items)
        #expect(Seeded.shuffled(items, seed: 100) != once)
        // A known value, so a change to the generator can't slip by.
        #expect(Seeded.hash("a") == 0xAF63_DC4C_8601_EC8C)
    }
}

@Suite("Places")
struct ItineraryTests {
    let ids = (1...5).map { "place-\($0)" }
    func day(_ offset: Int) -> DayKey { DayKey(year: 2026, month: 1, day: 1).adding(days: offset) }

    @Test func orderIsMadeOnceAndNewPlacesGoAtTheEnd() {
        let order = Itinerary.extend([], with: ids, seed: 1)
        #expect(Set(order) == Set(ids))
        #expect(Itinerary.extend(order, with: ids, seed: 1) == order)
        let more = Itinerary.extend(order, with: ids + ["place-6", "place-7"], seed: 1)
        #expect(Array(more.prefix(5)) == order)
        #expect(Set(more.suffix(2)) == ["place-6", "place-7"])
    }

    @Test func everyPlaceOnceThenEverydayStampsThenTheReturnVisit() throws {
        let order = Itinerary.extend([], with: ids, seed: 3)
        let earned = (0..<110).map(day)
        let visits = Itinerary.assign(earned: earned, order: order, ready: Set(ids), visits: [])
        #expect(visits.count == 110)
        #expect(visits.prefix(5).map(\.placeID) == order)
        #expect(visits.prefix(5).allSatisfy { $0.kind == .place })
        // Nothing repeats silently: after the places come everyday stamps, in turn.
        #expect(visits[5].kind == .everyday)
        #expect(visits[5...7].map(\.placeID) == Itinerary.everyday)
        let hundredth = visits[99]
        #expect(hundredth.number == 100)
        #expect(hundredth.kind == .returnVisit)
        #expect(hundredth.placeID == order[0])
        #expect(visits.filter { $0.kind == .returnVisit }.count == 1)
        #expect(visits[100].kind == .everyday)
    }

    @Test func onlyReadyPlacesAppear() {
        let order = Itinerary.extend([], with: ids, seed: 3)
        let ready: Set<String> = ["place-2", "place-4"]
        let visits = Itinerary.assign(earned: (0..<3).map(day), order: order, ready: ready, visits: [])
        #expect(Set(visits.prefix(2).map(\.placeID)) == ready)
        #expect(visits[2].kind == .everyday)
    }

    @Test func aPlaceNeverChangesOnceAssigned() {
        let order = Itinerary.extend([], with: ids, seed: 3)
        let first = Itinerary.assign(earned: [day(0), day(1)], order: order, ready: Set(ids), visits: [])
        // Later, an earlier day turns up (a trip from another time zone). It gets the next place;
        // the days already seen keep theirs.
        let later = Itinerary.assign(earned: [day(-1), day(0), day(1)], order: order, ready: Set(ids), visits: first)
        #expect(later.count == 1)
        #expect(later[0].day == day(-1))
        #expect(later[0].placeID == order[2])
    }

    @Test func duplicateVisitsForADayResolveToTheFirst() {
        let a = PlaceVisit(day: day(0), placeID: "place-1", kind: .place, number: 1)
        let b = PlaceVisit(day: day(0), placeID: "place-2", kind: .place, number: 2)
        #expect(Itinerary.resolve([b, a]) == [a])
    }

    @Test func readsTheBundledFormat() throws {
        let json = """
        {"version": 1, "places": [
          {"id": "cape-hatteras", "name": "Cape Hatteras", "country": "USA", "status": "ready", "drawing": "light",
           "fact": "The park runs full moon climbs of the lighthouse.",
           "factSource": {"label": "Commons", "url": "https://example.org"},
           "photo": {"title": "Lighthouse", "pageUrl": "https://example.org", "photographer": "NPS", "license": "Public domain"},
           "letters": {"penny": "I waved.", "walt": null, "dot": "  "}},
          {"id": "zermatt", "name": "Zermatt", "country": "Switzerland", "status": "incomplete", "drawing": "peak",
           "fact": "A fact.", "factSource": null, "photo": null, "letters": {"penny": null, "walt": null, "dot": null}},
          {"id": "Bad ID", "name": "Bad", "country": "Nowhere", "status": "ready", "drawing": "peak",
           "fact": "A fact.", "factSource": null, "photo": null, "letters": {"penny": null, "walt": null, "dot": null}},
          {"id": "cape-hatteras", "name": "Again", "country": "USA", "status": "ready", "drawing": "light",
           "fact": "A fact.", "factSource": null, "photo": null, "letters": {"penny": null, "walt": null, "dot": null}}
        ]}
        """
        let catalog = try PlaceCatalog(json: Data(json.utf8))
        #expect(catalog.places.count == 3)
        #expect(catalog.ready.map(\.id) == ["cape-hatteras"])
        let hatteras = try #require(catalog.place("cape-hatteras"))
        #expect(hatteras.name == "Cape Hatteras")
        #expect(hatteras.letter(from: .penny) == "I waved.")
        #expect(hatteras.letter(from: .walt) == nil)
        #expect(hatteras.letter(from: .dot) == nil)
    }

    @Test func anEntryWithAMissingFieldIsSkippedNotTheFile() throws {
        let json = """
        {"version": 1, "places": [
          {"id": "zermatt", "name": "Zermatt", "country": "Switzerland", "status": "incomplete", "drawing": "peak",
           "fact": null, "factSource": null, "photo": null, "letters": {"penny": null, "walt": null, "dot": null}},
          {"id": "kyoto", "name": "Kyoto", "country": "Japan", "status": "ready", "drawing": "gate",
           "fact": "A fact.", "factSource": null, "photo": null, "letters": {"penny": "Hi.", "walt": null, "dot": null}}
        ]}
        """
        let catalog = try PlaceCatalog(json: Data(json.utf8))
        #expect(catalog.places.map(\.id) == ["kyoto"])
    }

    /// The copy the app ships. Counts change when places are added: update them with the data.
    @Test func theShippedPlacesFileReads() throws {
        let url = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "App/Places/places.json")
        let catalog = try PlaceCatalog(json: Data(contentsOf: url))
        #expect(catalog.ready.count == 29)
        for place in catalog.ready {
            #expect(Traveler.allCases.allSatisfy { place.letter(from: $0) != nil }, "\(place.id) is missing a letter")
            #expect(place.photo != nil && place.factSource != nil, "\(place.id) is missing its photo or fact source")
        }
    }
}

@Suite("Morning notice")
struct MorningNoticeTests {
    let ny = calendar("America/New_York")

    @Test func eightTheNextMorning() {
        let fire = MorningNotice.fireDate(forEarned: DayKey(year: 2026, month: 12, day: 23), calendar: ny, busy: [])
        #expect(fire == moment(2026, 12, 24, 8, in: ny))
    }

    @Test func movesToTheEndOfATripRunningAtEight() {
        let sleep = RegularSchedule(days: Weekday.all, start: clock(22, 30), end: clock(8, 30))
        let work = RegularSchedule(days: days(2, 3, 4, 5, 6), start: clock(8, 30), end: clock(17))
        let day = DayKey(year: 2026, month: 12, day: 23) // Wednesday; the 24th is a Thursday
        let busy = MorningNotice.busyIntervals([sleep, work], forEarned: day, calendar: ny)
        // Sleep runs to 8:30, then work starts at 8:30: the notice waits for both.
        #expect(MorningNotice.fireDate(forEarned: day, calendar: ny, busy: busy) == moment(2026, 12, 24, 17, in: ny))
        // On a Saturday morning only the sleep trip runs.
        let friday = DayKey(year: 2026, month: 12, day: 25)
        let weekend = MorningNotice.busyIntervals([sleep, work], forEarned: friday, calendar: ny)
        #expect(MorningNotice.fireDate(forEarned: friday, calendar: ny, busy: weekend) == moment(2026, 12, 26, 8, 30, in: ny))
    }

    @Test func aTripEndingAtEightDoesNotMoveIt() {
        let sleep = RegularSchedule(days: Weekday.all, start: clock(23), end: clock(8))
        let day = DayKey(year: 2026, month: 12, day: 23)
        let busy = MorningNotice.busyIntervals([sleep], forEarned: day, calendar: ny)
        #expect(MorningNotice.fireDate(forEarned: day, calendar: ny, busy: busy) == moment(2026, 12, 24, 8, in: ny))
    }
}

@Suite("SVG paths")
struct SVGPathTests {
    @Test func readsAbsoluteAndRelativeSteps() throws {
        let commands = try #require(SVGPath.parse("M10 20L30 40H50V60h5v-5l-5-5Z"))
        #expect(commands == [
            .move(Point2(10, 20)), .line(Point2(30, 40)), .line(Point2(50, 40)), .line(Point2(50, 60)),
            .line(Point2(55, 60)), .line(Point2(55, 55)), .line(Point2(50, 50)), .close,
        ])
    }

    @Test func extraPairsAfterAMoveAreLines() throws {
        #expect(SVGPath.parse("M0 0 10 10 20 0") == [.move(Point2(0, 0)), .line(Point2(10, 10)), .line(Point2(20, 0))])
        #expect(SVGPath.parse("m5 5 10 0") == [.move(Point2(5, 5)), .line(Point2(15, 5))])
    }

    @Test func readsCompactNumbers() throws {
        let commands = try #require(SVGPath.parse("M45.5 34V26H54.5M.5-1.5l1e1-2.5"))
        #expect(commands == [
            .move(Point2(45.5, 34)), .line(Point2(45.5, 26)), .line(Point2(54.5, 26)),
            .move(Point2(0.5, -1.5)), .line(Point2(10.5, -4)),
        ])
    }

    @Test func curvesAndShorthands() throws {
        let commands = try #require(SVGPath.parse("M0 0C10 0 20 10 20 20S30 40 40 40Q50 40 50 50T60 60"))
        #expect(commands[2] == .cubic(control1: Point2(20, 30), control2: Point2(30, 40), to: Point2(40, 40)))
        #expect(commands[4] == .quad(control: Point2(50, 60), to: Point2(60, 60)))
    }

    @Test func arcsBecomeCurvesThatEndInTheRightPlace() throws {
        // The designs draw circles as one arc between two nearly equal points.
        let circle = try #require(SVGPath.parse("M50 5a45 45 0 1 0 .01 0Z"))
        guard case .cubic(_, _, let end) = circle[circle.count - 2] else {
            Issue.record("Expected a curve")
            return
        }
        #expect(abs(end.x - 50.01) < 1e-9 && abs(end.y - 5) < 1e-9)
        #expect(circle.count >= 6) // move, at least four quarter curves, close
        // Every point of a quarter of the circle stays on it.
        let quarter = SVGPath.arc(from: Point2(100, 50), to: Point2(50, 100), rx: 50, ry: 50, rotation: 0, large: false, sweep: true)
        #expect(quarter.count == 1)
        // Flags written with no space between them.
        #expect(SVGPath.parse("M55 23a18 18 0 1 0 11 27a15 15 0 0 1-11-27Z") != nil)
    }

    @Test func rejectsBadData() {
        #expect(SVGPath.parse("10 10") == nil)
        #expect(SVGPath.parse("M10") == nil)
        #expect(SVGPath.parse("M10 10X5") == nil)
        #expect(SVGPath.parse("") == [])
    }
}
