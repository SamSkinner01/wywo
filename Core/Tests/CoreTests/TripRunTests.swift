import Foundation
import Testing
@testable import Core

@Suite("Trip starts and ends")
struct TripRunTests {
    let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func state(_ occurrence: String, _ phase: TripRunState.Phase, plannedEnd: Date? = nil) -> TripRunState {
        TripRunState(occurrenceID: occurrence, phase: phase, startedAt: now.addingTimeInterval(-3600), plannedEnd: plannedEnd ?? now.addingTimeInterval(3600))
    }

    @Test func firstStartBegins() {
        #expect(TripRunMachine.onStart(current: nil, occurrenceID: "a") == .begin(finishingPrevious: nil))
    }

    @Test func repeatedStartReappliesWithoutANewEvent() {
        #expect(TripRunMachine.onStart(current: state("a", .open), occurrenceID: "a") == .reapply)
    }

    @Test func endedRunNeverRestarts() {
        #expect(TripRunMachine.onStart(current: state("a", .closed), occurrenceID: "a") == .ignore)
    }

    @Test func newRunAfterAClosedOne() {
        #expect(TripRunMachine.onStart(current: state("a", .closed), occurrenceID: "b") == .begin(finishingPrevious: nil))
    }

    @Test func newRunWhileAnOldOneIsStillOpenFinishesTheOldOne() {
        let stale = state("a", .open)
        #expect(TripRunMachine.onStart(current: stale, occurrenceID: "b") == .begin(finishingPrevious: stale))
    }

    @Test func aPickedUpRunCountsAsTheSameRun() {
        #expect(TripRunMachine.onStart(current: state("a+1", .open), occurrenceID: "a") == .reapply)
        #expect(TripRunMachine.onStart(current: state("a+2", .closed), occurrenceID: "a") == .ignore)
        let stale = state("a+1", .open)
        #expect(TripRunMachine.onStart(current: stale, occurrenceID: "b") == .begin(finishingPrevious: stale))
    }

    @Test func endFinishesAnOpenRun() {
        let open = state("a", .open, plannedEnd: now.addingTimeInterval(10))
        #expect(TripRunMachine.onEnd(current: open, now: now) == .finish(occurrenceID: "a", at: now))
    }

    @Test func lateEndIsRecordedAtThePlannedEnd() {
        let plannedEnd = now.addingTimeInterval(-900)
        let open = state("a", .open, plannedEnd: plannedEnd)
        #expect(TripRunMachine.onEnd(current: open, now: now) == .finish(occurrenceID: "a", at: plannedEnd))
    }

    @Test func endAfterAnEarlyEndDoesNothing() {
        #expect(TripRunMachine.onEnd(current: state("a", .closed), now: now) == .nothing)
        #expect(TripRunMachine.onEnd(current: nil, now: now) == .nothing)
    }

    @Test func overdue() {
        let open = state("a", .open, plannedEnd: now.addingTimeInterval(-60))
        #expect(!TripRunMachine.isOverdue(open, now: now))
        #expect(TripRunMachine.isOverdue(open, now: now.addingTimeInterval(120)))
        #expect(!TripRunMachine.isOverdue(state("a", .closed, plannedEnd: now.addingTimeInterval(-9999)), now: now))
    }

    @Test func activityNamesRoundTrip() {
        let id = UUID()
        for kind in [TripKey.Kind.regular, .manual] {
            let parsed = TripKey.parse(activityName: TripKey.activityName(for: id, kind: kind))
            #expect(parsed?.tripID == id)
            #expect(parsed?.kind == kind)
        }
        #expect(TripKey.activityName(for: id, kind: .regular) != TripKey.activityName(for: id, kind: .manual))
        #expect(TripKey.parse(activityName: "trip.not-a-uuid") == nil)
        #expect(TripKey.parse(activityName: id.uuidString) == nil)
        #expect(TripKey.parse(activityName: "other.\(id.uuidString)") == nil)
    }

    @Test func handStartedTripsShareOneStore() {
        // Apple allows 50 stores per process. Hand-started trips must not create one each.
        let manualStores = Set((0..<100).map { _ in TripKey.storeName(for: UUID(), kind: .manual) })
        #expect(manualStores == [TripKey.manualStoreName])
        let a = UUID(), b = UUID()
        #expect(TripKey.storeName(for: a, kind: .regular) != TripKey.storeName(for: b, kind: .regular))
        #expect(TripKey.storeName(for: a, kind: .regular) != TripKey.manualStoreName)
    }
}

@Suite("Unlock secrets")
struct UnlockSecretTests {
    @Test func tokensAreRandomAndTheRightLength() {
        var generator = SeededGenerator(state: 1)
        let first = UnlockSecret.makeToken(using: &generator)
        let second = UnlockSecret.makeToken(using: &generator)
        #expect(first.count == UnlockSecret.tokenLength)
        #expect(first != second)
        #expect(UnlockSecret.makeToken() != UnlockSecret.makeToken())
    }

    @Test func hashIsSHA256Hex() {
        #expect(UnlockSecret.hash(Data(count: 32)) == "66687aadf862bd776c8fc18b8e9f8e20089714856ee233b3902a591d0d5f2925")
    }

    @Test func onlyThePairedTokenMatches() {
        var generator = SeededGenerator(state: 7)
        let paired = UnlockSecret.makeToken(using: &generator)
        let other = UnlockSecret.makeToken(using: &generator)
        let stored: Set = [UnlockSecret.hash(paired)]
        #expect(UnlockSecret.matches(paired, storedHashes: stored))
        #expect(!UnlockSecret.matches(other, storedHashes: stored))
        #expect(!UnlockSecret.matches(paired.prefix(16), storedHashes: [UnlockSecret.hash(paired.prefix(16))]))
    }

    @Test func qrCodesCarryTheTokenAndNothingElse() throws {
        var generator = SeededGenerator(state: 5)
        let token = UnlockSecret.makeToken(using: &generator)
        let payload = UnlockSecret.qrPayload(token)
        #expect(payload.hasPrefix("wywo-unlock:"))
        #expect(!payload.contains("="))
        #expect(UnlockSecret.token(fromQRPayload: payload) == token)
        #expect(UnlockSecret.token(fromQRPayload: "https://example.org") == nil)
        #expect(UnlockSecret.token(fromQRPayload: "wywo-unlock:abc") == nil)
        #expect(UnlockSecret.token(fromQRPayload: "wywo-unlock:" + String(repeating: "A", count: 200)) == nil)
        #expect(UnlockSecret.token(fromQRPayload: payload + "!") == nil)
    }

    @Test func aCodeTheAppMadeScansAsItsOwnToken() {
        var generator = SeededGenerator(state: 6)
        let token = UnlockSecret.makeToken(using: &generator)
        #expect(UnlockSecret.token(fromScanned: UnlockSecret.qrPayload(token)) == token)
    }

    @Test func anyOtherCodeStandsForTheSameTokenEveryTime() throws {
        let poster = try #require(UnlockSecret.token(fromScanned: "https://example.org/menu?table=4"))
        #expect(poster.count == UnlockSecret.tokenLength)
        #expect(UnlockSecret.token(fromScanned: "https://example.org/menu?table=4") == poster)
        #expect(UnlockSecret.token(fromScanned: "https://example.org/menu?table=5") != poster)
        // Its token isn't just the hash of the text, so the stored hash says nothing direct about the code.
        #expect(UnlockSecret.hash(poster) != UnlockSecret.hash(Data("https://example.org/menu?table=4".utf8)))
        // Something that looks like ours but isn't one counts as any other code.
        #expect(UnlockSecret.token(fromScanned: "wywo-unlock:abc")?.count == UnlockSecret.tokenLength)
        #expect(UnlockSecret.token(fromScanned: "") == nil)
    }

    @Test func aPairedExistingCodeEndsATripAndOthersDont() throws {
        let fridge = try #require(UnlockSecret.token(fromScanned: "SN-4471-ACME-FRIDGE"))
        let paired: Set<String> = [UnlockSecret.hash(fridge)]
        let again = try #require(UnlockSecret.token(fromScanned: "SN-4471-ACME-FRIDGE"))
        let other = try #require(UnlockSecret.token(fromScanned: "SN-4472-ACME-FRIDGE"))
        #expect(UnlockSecret.verdict(for: again, paired: paired, chosen: nil) == .accepted)
        #expect(UnlockSecret.verdict(for: other, paired: paired, chosen: nil) == .notPaired)
    }

    @Test func aTripTakesAnyPairedTagUnlessItChoseSome() {
        var generator = SeededGenerator(state: 9)
        let desk = UnlockSecret.makeToken(using: &generator)
        let door = UnlockSecret.makeToken(using: &generator)
        let stranger = UnlockSecret.makeToken(using: &generator)
        let paired: Set = [UnlockSecret.hash(desk), UnlockSecret.hash(door)]

        #expect(UnlockSecret.verdict(for: desk, paired: paired, chosen: nil) == .accepted)
        #expect(UnlockSecret.verdict(for: door, paired: paired, chosen: nil) == .accepted)
        #expect(UnlockSecret.verdict(for: stranger, paired: paired, chosen: nil) == .notPaired)

        let onlyDesk: Set = [UnlockSecret.hash(desk)]
        #expect(UnlockSecret.verdict(for: desk, paired: paired, chosen: onlyDesk) == .accepted)
        #expect(UnlockSecret.verdict(for: door, paired: paired, chosen: onlyDesk) == .notForThisTrip)
        #expect(UnlockSecret.verdict(for: stranger, paired: paired, chosen: onlyDesk) == .notPaired)
    }

    @Test func aTripWhoseChosenTagsWereForgottenTakesAnyAgain() {
        var generator = SeededGenerator(state: 11)
        let desk = UnlockSecret.makeToken(using: &generator)
        let door = UnlockSecret.makeToken(using: &generator)
        let forgotten = UnlockSecret.hash(UnlockSecret.makeToken(using: &generator))
        let paired: Set = [UnlockSecret.hash(desk), UnlockSecret.hash(door)]

        #expect(UnlockSecret.accepted(paired: paired, chosen: [forgotten]) == paired)
        #expect(UnlockSecret.accepted(paired: paired, chosen: []) == paired)
        #expect(UnlockSecret.accepted(paired: paired, chosen: [forgotten, UnlockSecret.hash(door)]) == [UnlockSecret.hash(door)])
        #expect(UnlockSecret.verdict(for: desk, paired: paired, chosen: [forgotten]) == .accepted)
        #expect(UnlockSecret.accepted(paired: [], chosen: [forgotten]).isEmpty)
    }
}
