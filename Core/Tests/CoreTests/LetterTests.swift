import Foundation
import Testing
@testable import Core

/// Made-up places, so the tests don't depend on the shipped data.
func testPlace(
    _ id: String,
    name: String,
    country: String = "Testland",
    fact: String,
    penny: String? = nil,
    walt: String? = nil,
    dot: String? = nil
) -> Place {
    var letters: [String: String] = [:]
    letters["penny"] = penny
    letters["walt"] = walt
    letters["dot"] = dot
    let json: [String: Any] = [
        "id": id, "name": name, "country": country, "status": "ready", "drawing": "light",
        "fact": fact, "letters": letters,
    ]
    let data = try! JSONSerialization.data(withJSONObject: json)
    return try! JSONDecoder().decode(Place.self, from: data)
}

/// Replies in order; an error where the model fails. Repeats the last reply when it runs out.
actor FakeModel: LetterModel {
    struct Failure: Error {}
    private var replies: [String?]
    private(set) var calls = 0

    init(_ replies: [String?]) {
        self.replies = replies
    }

    func write(instructions: String, prompt: String) async throws -> String {
        calls += 1
        let reply = replies.count > 1 ? replies.removeFirst() : replies.first ?? nil
        guard let reply else { throw Failure() }
        return reply
    }
}

@Suite("Letter checks")
struct LetterCheckTests {
    let context = LetterCheck.Context(
        fact: "The old mill has 4,900 bricks and twelve doors.",
        placeName: "Mill Bay",
        country: "Testland",
        otherPlaces: ["Harbor Point", "Otherland", "Bay"]
    )

    func problems(_ letter: String, _ context: LetterCheck.Context? = nil) -> [LetterCheck.Problem] {
        LetterCheck.problems(in: letter, context: context ?? self.context)
    }

    @Test func aGoodLetterPasses() {
        #expect(problems("I knocked on every door of the mill. Twelve. Nobody was in.") == [])
    }

    @Test func emptyOrTooLong() {
        #expect(problems("  ") == [.empty])
        let long = String(repeating: "I walked. ", count: 17)
        #expect(problems(long).contains(.tooLong(characters: long.trimmingCharacters(in: .whitespaces).count)))
        #expect(!problems(String(repeating: "a", count: 160)).contains { if case .tooLong = $0 { true } else { false } })
    }

    @Test func numbersMustComeFromTheFact() {
        // Digits and words both count, and "4,900" is the same number as "4900".
        #expect(problems("I counted 4900 bricks. Every one of them.") == [])
        #expect(problems("Four thousand nine hundred bricks. I checked.") == [])
        #expect(problems("12 doors. I tried 2.") == [.numberNotInFact("2")])
        #expect(problems("It's 300 years old.") == [.numberNotInFact("300")])
        #expect(problems("A hundred bricks short of a wall.") == [.numberNotInFact("100")])
        // "One" alone isn't a quantity here.
        #expect(problems("No one was in. I left a note at the mill.") == [])
    }

    @Test func numbersAreReadFromWordsAndDigits() {
        #expect(LetterCheck.numbers(in: "twenty-one tunnels and a dozen") == ["21", "12"])
        #expect(LetterCheck.numbers(in: "3,440 meters, or 3.50 km") == ["3440", "3.5"])
        #expect(LetterCheck.numbers(in: "one hundred and ten") == ["110"])
        #expect(LetterCheck.numbers(in: "the one with the bridge") == [])
    }

    @Test func noOtherPlace() {
        #expect(problems("Nicer than Harbor Point.") == [.namesAnotherPlace("Harbor Point")])
        #expect(problems("Better than otherland.") == [.namesAnotherPlace("Otherland")])
        // "Bay" is another place's name, but also part of this place's own.
        #expect(problems("The bay was quiet. So was the mill.") == [])
        var tagged = context
        tagged.taggedPlaces = ["Lisbon"]
        #expect(problems("Like Lisbon, with fewer doors.", tagged) == [.namesAnotherPlace("Lisbon")])
    }

    @Test func notSignedOrInTheThirdPerson() {
        #expect(problems("Penny went in. She counted the doors.") == [.namesTraveler("Penny")])
    }

    @Test func nothingAddedToTheFact() {
        #expect(problems("The mill was cold. I kept my coat on.") == [.claimNotInFact("cold")])
        #expect(problems("The tallest mill I've met.") == [.claimNotInFact("tallest")])
        var windy = context
        windy.fact = "It's the windiest, coldest bay in Testland. The mill is always cold."
        #expect(problems("Cold mill. Nice doors.", windy) == [])
    }

    @Test func nothingLeftFromThePrompt() {
        #expect(problems("Dear [Friend's name], the mill has doors.") == [.leftover])
        #expect(problems("**Mill Bay** Lots of doors.") == [.leftover])
        #expect(problems("Postcard from Mill Bay") == [.leftover])
        #expect(problems("- Doors. - More doors.") == [.leftover])
    }

    @Test func noRepeats() {
        var recent = context
        recent.earlier = ["I knocked on every door. Nobody was in. I left a note."]
        #expect(problems("I knocked on every door. Nobody was in. I left two notes.", recent).contains {
            if case .repeats = $0 { true } else { false }
        })
        // One sentence lifted whole is a repeat too.
        recent.earlier = ["The doors were green. I counted them. Then I had a nap on the step."]
        #expect(problems("Twelve doors at the mill. I counted them.", recent).contains {
            if case .repeats = $0 { true } else { false }
        })
        // Reciting the fact isn't a postcard.
        #expect(problems("The old mill has 4,900 bricks and twelve doors!") == [.repeats(context.fact)])
    }

    @Test func similarityIsOneForTheSameWords() {
        #expect(LetterCheck.similarity("I walked to the mill.", "i walked to the MILL") == 1)
        #expect(LetterCheck.similarity("I walked to the mill.", "Nothing alike here at all.") == 0)
    }
}

@Suite("Tidying a reply")
struct LetterTidyTests {
    @Test func labelsGreetingsQuotesAndSignaturesGo() {
        #expect(LetterCheck.tidy("Penny's postcard from Mill Bay: I counted the doors.") == "I counted the doors.")
        #expect(LetterCheck.tidy("Walt: Took the shortcut.") == "Took the shortcut.")
        #expect(LetterCheck.tidy("\"Twelve doors.\"") == "Twelve doors.")
        #expect(LetterCheck.tidy("Dear friend, the mill is fine.") == "the mill is fine.")
        #expect(LetterCheck.tidy("Hello! Twelve doors.") == "Twelve doors.")
        #expect(LetterCheck.tidy("To my friend, twelve doors.") == "twelve doors.")
        #expect(LetterCheck.tidy("To be fair, twelve is a lot of doors.") == "To be fair, twelve is a lot of doors.")
        #expect(LetterCheck.tidy("Twelve doors.\n\nLove, Dot") == "Twelve doors.")
        #expect(LetterCheck.tidy("Twelve doors. - Walt") == "Twelve doors.")
        #expect(LetterCheck.tidy("Twelve doors. Penny") == "Twelve doors.")
        #expect(LetterCheck.tidy("Twelve doors. Sincerely") == "Twelve doors.")
        #expect(LetterCheck.tidy("  Twelve\n doors.  ") == "Twelve doors.")
    }

    @Test func aNameInsideASentenceStaysSoTheCheckSeesIt() {
        #expect(LetterCheck.tidy("I met Walt") == "I met Walt")
        #expect(LetterCheck.tidy("This is the best") == "This is the best")
    }
}

@Suite("Letter prompt")
struct LetterPromptTests {
    let catalog = PlaceCatalog(places: (1...8).map { number in
        testPlace(
            "place-\(number)", name: "Place \(number)", fact: "Fact number \(number).",
            penny: "Penny's letter \(number).", walt: number <= 2 ? "Walt's letter \(number)." : nil
        )
    })

    @Test func showsTheFactAndAtMostFiveOtherLetters() {
        let place = catalog.places[0]
        let prompt = LetterPrompt(traveler: .penny, place: place, catalog: catalog)
        #expect(prompt.examples.count == LetterPrompt.exampleCount)
        #expect(!prompt.examples.contains("Penny's letter 1."))
        #expect(prompt.examples.allSatisfy { $0.hasPrefix("Penny's letter") })
        #expect(prompt.prompt.contains("Fact number 1."))
        #expect(prompt.prompt.contains("Place 1, Testland"))
        #expect(prompt.examples.allSatisfy { prompt.prompt.contains($0) })
        #expect(prompt.instructions.contains("You are Penny."))
        #expect(prompt == LetterPrompt(traveler: .penny, place: place, catalog: catalog))
    }

    @Test func fewWrittenLettersAreFilledFromTheDesigns() {
        let prompt = LetterPrompt(traveler: .walt, place: catalog.places[0], catalog: catalog)
        #expect(Set(prompt.examples) == Set(["Walt's letter 2."] + LetterPrompt.designLines(.walt)))
    }

    @Test func theTimeBackIsNeverInIt() {
        for traveler in Traveler.allCases {
            let prompt = LetterPrompt(traveler: traveler, place: catalog.places[3], catalog: catalog)
            #expect(!prompt.prompt.contains("hour"))
            #expect(!prompt.prompt.contains("minute"))
        }
    }
}

@Suite("Making a letter")
struct LetterMakerTests {
    let place = testPlace("mill-bay", name: "Mill Bay", fact: "The old mill has twelve doors.", penny: "I knocked on all twelve. Nobody home.")
    let other = testPlace("harbor-point", name: "Harbor Point", fact: "A pier.", penny: "I sat on the pier and counted gulls.")
    var catalog: PlaceCatalog { PlaceCatalog(places: [place, other]) }

    func make(_ model: FakeModel?, recent: [String] = []) async -> LetterMaker.Outcome {
        let prompt = LetterPrompt(traveler: .penny, place: place, catalog: catalog)
        let context = LetterCheck.Context(place: place, catalog: catalog, recent: recent)
        return await LetterMaker.make(prompt, context: context, model: model)
    }

    @Test func noModelMeansTheWrittenLetter() async {
        let outcome = await make(nil)
        #expect(outcome == .noModel)
        #expect(LetterMaker.choose(generated: outcome.letter, written: place.letter(from: .penny)) == "I knocked on all twelve. Nobody home.")
        #expect(LetterMaker.choose(generated: "A new one.", written: "The written one.") == "A new one.")
    }

    @Test func triesAgainAfterABadLetter() async {
        let model = FakeModel(["Better than Harbor Point.", "Twelve doors. I used the third one."])
        let outcome = await make(model)
        #expect(outcome == .made("Twelve doors. I used the third one."))
        #expect(await model.calls == 2)
    }

    @Test func givesUpAfterThreeTries() async {
        let model = FakeModel(["It has 13 doors."])
        guard case .rejected(let rejections) = await make(model) else {
            Issue.record("expected rejections")
            return
        }
        #expect(rejections.count == LetterMaker.attempts)
        #expect(rejections.allSatisfy { $0.problems == [.numberNotInFact("13")] })
    }

    @Test func aModelThatFailsGivesFailed() async {
        #expect(await make(FakeModel([nil])) == .failed)
    }

    @Test func anExampleCopiedBackIsARepeat() async {
        let outcome = await make(FakeModel(["I sat on the pier and counted gulls."]))
        guard case .rejected(let rejections) = outcome else {
            Issue.record("expected rejections")
            return
        }
        #expect(rejections[0].problems.contains(.repeats("I sat on the pier and counted gulls.")))
    }

    @Test func recentLettersAreNotRepeated() async {
        let used = "Twelve doors. I used the third one."
        let outcome = await make(FakeModel([used, "Twelve doors, all shut. I waited."]), recent: [used])
        #expect(outcome == .made("Twelve doors, all shut. I waited."))
    }

    @Test func theContextKnowsEveryOtherPlace() {
        let context = LetterCheck.Context(place: place, catalog: catalog, recent: Array(repeating: "x", count: 30))
        #expect(context.otherPlaces == ["Harbor Point", "Testland"])
        #expect(context.earlier.count == LetterCheck.recentKept)
    }
}

@Suite("Places ahead")
struct UpcomingTests {
    @Test func theNextUnusedReadyPlacesInOrder() {
        let order = ["a", "b", "c", "d", "e"]
        let used = [PlaceVisit(day: DayKey(year: 2026, month: 12, day: 1), placeID: "a", kind: .place, number: 1)]
        #expect(Itinerary.upcoming(order: order, ready: ["a", "b", "d", "e"], visits: used, count: 2) == ["b", "d"])
        #expect(Itinerary.upcoming(order: order, ready: ["a"], visits: used, count: 2) == [])
    }
}
