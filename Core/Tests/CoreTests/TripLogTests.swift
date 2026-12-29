import Foundation
import Testing
@testable import Core

@Suite("Trip log")
struct TripLogTests {
    let ny = calendar("America/New_York")

    @Test func finishedTripCountsItsLength() throws {
        let trip = UUID()
        let start = moment(2026, 12, 23, 9, in: ny)
        let records = TripLog.records(from: [
            .make(.started, trip: trip, at: start, plannedEnd: start.addingTimeInterval(1200)),
            .make(.finished, trip: trip, at: start.addingTimeInterval(1200), writer: .monitor),
        ])
        let record = try #require(records.first)
        #expect(records.count == 1)
        #expect(record.length == 1200)
        #expect(TripLog.timeBack(records) == 1200)
    }

    @Test func inProgressTripDoesNotCountYet() {
        let trip = UUID()
        let records = TripLog.records(from: [.make(.started, trip: trip, at: moment(2026, 12, 23, 9, in: ny))])
        #expect(records.first?.outcome == .inProgress)
        #expect(TripLog.timeBack(records) == 0)
    }

    @Test func endedEarlyStillCountsTowardTimeBack() {
        let trip = UUID()
        let start = moment(2026, 12, 23, 9, in: ny)
        let records = TripLog.records(from: [
            .make(.started, trip: trip, at: start),
            .make(.endedEarly, trip: trip, at: start.addingTimeInterval(600), method: .nfcTag),
        ])
        #expect(records.first?.outcome == .endedEarly(at: start.addingTimeInterval(600), timeZoneID: "America/New_York", method: .nfcTag))
        #expect(TripLog.timeBack(records) == 600)
    }

    @Test func duplicatesFromAppAndMonitorCollapse() {
        let trip = UUID()
        let start = moment(2026, 12, 23, 9, in: ny)
        let records = TripLog.records(from: [
            .make(.started, trip: trip, at: start.addingTimeInterval(2), writer: .monitor),
            .make(.started, trip: trip, at: start, writer: .app),
            .make(.finished, trip: trip, at: start.addingTimeInterval(3601), writer: .app),
            .make(.finished, trip: trip, at: start.addingTimeInterval(3600), writer: .monitor),
        ])
        #expect(records.count == 1)
        #expect(records.first?.start == start)
        #expect(records.first?.endedAt == start.addingTimeInterval(3600))
    }

    @Test func firstEndWinsSoAnEarlyEndIsNotOverwrittenByTheSchedule() {
        let trip = UUID()
        let start = moment(2026, 12, 23, 9, in: ny)
        let records = TripLog.records(from: [
            .make(.started, trip: trip, at: start),
            .make(.endedEarly, trip: trip, at: start.addingTimeInterval(300)),
            .make(.finished, trip: trip, at: start.addingTimeInterval(3600), writer: .monitor),
        ])
        guard case .endedEarly? = records.first?.outcome else {
            Issue.record("Expected the early end to win")
            return
        }
    }

    @Test func endWithoutStartIsIgnored() {
        let records = TripLog.records(from: [.make(.finished, trip: UUID(), at: moment(2026, 12, 23, 9, in: ny))])
        #expect(records.isEmpty)
    }

    @Test func clockMovedBackwardNeverGivesNegativeTime() {
        let trip = UUID()
        let start = moment(2026, 12, 23, 9, in: ny)
        let records = TripLog.records(from: [
            .make(.started, trip: trip, at: start),
            .make(.finished, trip: trip, at: start.addingTimeInterval(-500)),
        ])
        #expect(records.first?.endedAt != nil)
        #expect(records.first?.length == 0)
        #expect(TripLog.timeBack(records) == 0)
    }

    @Test func malformedEventsAreDropped() {
        let trip = UUID()
        let start = moment(2026, 12, 23, 9, in: ny)
        let noPlannedEnd = TripEvent(kind: .started, tripID: trip, occurrenceID: "x", at: start, timeZoneID: "UTC", writer: .app)
        let plannedEndBeforeStart = TripEvent(kind: .started, tripID: trip, occurrenceID: "y", at: start, timeZoneID: "UTC", plannedEnd: start, writer: .app)
        let earlyWithoutMethod = TripEvent(kind: .endedEarly, tripID: trip, occurrenceID: "z", at: start, timeZoneID: "UTC", writer: .app)
        let hugeID = TripEvent(kind: .finished, tripID: trip, occurrenceID: String(repeating: "a", count: 500), at: start, timeZoneID: "UTC", writer: .app)
        for event in [noPlannedEnd, plannedEndBeforeStart, earlyWithoutMethod, hugeID] {
            #expect(!event.isWellFormed)
        }
        #expect(TripLog.records(from: [noPlannedEnd, plannedEndBeforeStart]).isEmpty)
    }

    @Test func severalTripsInADaySomeEndedEarly() {
        let start = moment(2026, 12, 23, 8, in: ny)
        var events: [TripEvent] = []
        for index in 0..<4 {
            let trip = UUID()
            let tripStart = start.addingTimeInterval(Double(index) * 7200)
            events.append(.make(.started, trip: trip, at: tripStart))
            if index.isMultiple(of: 2) {
                events.append(.make(.finished, trip: trip, at: tripStart.addingTimeInterval(3600)))
            } else {
                events.append(.make(.endedEarly, trip: trip, at: tripStart.addingTimeInterval(900)))
            }
        }
        let records = TripLog.records(from: events.shuffled())
        #expect(records.count == 4)
        #expect(TripLog.timeBack(records) == 3600 * 2 + 900 * 2)
        #expect(records.map(\.start) == records.map(\.start).sorted())
    }

    @Test func occurrenceIDs() {
        let trip = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        #expect(OccurrenceID.manual(tripID: trip) == "00000000-0000-0000-0000-000000000001")
        #expect(OccurrenceID.regular(tripID: trip, startDay: DayKey(year: 2026, month: 1, day: 5))
            == "00000000-0000-0000-0000-000000000001@2026-01-05")
        #expect(OccurrenceID.regular(tripID: trip, startDay: DayKey(year: 2026, month: 1, day: 5)).count <= OccurrenceID.maximumLength)
    }
}

@Suite("Emergency exits")
struct EmergencyExitTests {
    @Test func threePerCalendarMonth() {
        let ny = calendar("America/New_York")
        func exit(_ day: Int, month: Int = 12) -> TripEvent { .make(.endedEarly, trip: UUID(), at: moment(2026, month, day, 12, in: ny), method: .emergency) }
        func records(_ exits: [TripEvent]) -> [TripRecord] {
            TripLog.records(from: exits.flatMap { exit in
                [TripEvent.make(.started, trip: exit.tripID, at: exit.at.addingTimeInterval(-60)), exit]
            })
        }
        let now = moment(2026, 12, 23, 12, in: ny)
        #expect(EmergencyExits.remaining([], now: now, calendar: ny) == 3)
        #expect(EmergencyExits.remaining(records([exit(2), exit(9)]), now: now, calendar: ny) == 1)
        #expect(EmergencyExits.remaining(records([exit(2), exit(9), exit(10), exit(11)]), now: now, calendar: ny) == 0)
        // Last month's exits don't count.
        #expect(EmergencyExits.remaining(records([exit(28, month: 11), exit(29, month: 11)]), now: now, calendar: ny) == 3)
    }

    @Test func developerModeNeverRunsOut() {
        let ny = calendar("America/New_York")
        let now = moment(2026, 12, 23, 12, in: ny)
        let used = TripLog.records(from: (1...5).flatMap { day -> [TripEvent] in
            let trip = UUID()
            let at = moment(2026, 12, day, 12, in: ny)
            return [.make(.started, trip: trip, at: at.addingTimeInterval(-60)), .make(.endedEarly, trip: trip, at: at, method: .emergency)]
        })
        #expect(EmergencyExits.canUse(used, now: now, calendar: ny, unlimited: true))
        #expect(!EmergencyExits.canUse(used, now: now, calendar: ny, unlimited: false))
        #expect(EmergencyExits.canUse([], now: now, calendar: ny, unlimited: false))
        // Exits used in developer mode still count once it's off.
        #expect(EmergencyExits.remaining(used, now: now, calendar: ny) == 0)
    }

    @Test func aTagOrCodeRuleNeedsOneOfItsKindPaired() {
        for rule in [UnlockRule.justTap, .waitFiveMinutes] {
            #expect(rule.isUsable(pairedTags: 0, pairedCodes: 0))
            #expect(!rule.needsPairing)
        }
        #expect(UnlockRule.nfcTag.needsPairing && UnlockRule.qrCode.needsPairing)
        #expect(!UnlockRule.nfcTag.isUsable(pairedTags: 0, pairedCodes: 0))
        #expect(!UnlockRule.nfcTag.isUsable(pairedTags: 0, pairedCodes: 2))
        #expect(UnlockRule.nfcTag.isUsable(pairedTags: 1, pairedCodes: 0))
        #expect(!UnlockRule.qrCode.isUsable(pairedTags: 0, pairedCodes: 0))
        #expect(!UnlockRule.qrCode.isUsable(pairedTags: 2, pairedCodes: 0))
        #expect(UnlockRule.qrCode.isUsable(pairedTags: 0, pairedCodes: 1))
    }

    @Test func eachRuleAllowsOnlyItsOwnWayBackPlusEmergency() {
        #expect(UnlockRule.nfcTag.allows(.nfcTag))
        #expect(!UnlockRule.nfcTag.allows(.justTap))
        #expect(!UnlockRule.nfcTag.allows(.qrCode))
        #expect(UnlockRule.justTap.allows(.justTap))
        #expect(!UnlockRule.justTap.allows(.nfcTag))
        #expect(UnlockRule.waitFiveMinutes.allows(.waited))
        #expect(UnlockRule.qrCode.allows(.qrCode))
        for rule in UnlockRule.allCases {
            #expect(rule.allows(.emergency))
        }
    }

    @Test func otherEarlyEndsDoNotUseExits() {
        let ny = calendar("America/New_York")
        let trip = UUID()
        let start = moment(2026, 12, 23, 9, in: ny)
        let records = TripLog.records(from: [
            .make(.started, trip: trip, at: start),
            .make(.endedEarly, trip: trip, at: start.addingTimeInterval(60), method: .nfcTag),
        ])
        #expect(EmergencyExits.remaining(records, now: start, calendar: ny) == 3)
    }

    @Test func monthIsReadInTheGivenTimeZone() {
        // 2026-12-01 03:00 UTC is still November 30 in New York.
        let utc = calendar("UTC")
        let ny = calendar("America/New_York")
        let trip = UUID()
        let at = moment(2026, 12, 1, 3, in: utc)
        let records = TripLog.records(from: [
            .make(.started, trip: trip, at: at.addingTimeInterval(-60)),
            .make(.endedEarly, trip: trip, at: at, method: .emergency),
        ])
        #expect(EmergencyExits.remaining(records, now: moment(2026, 12, 15, in: ny), calendar: ny) == 3)
        #expect(EmergencyExits.remaining(records, now: moment(2026, 12, 15, in: utc), calendar: utc) == 2)
    }
}
