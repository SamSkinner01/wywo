import Testing
@testable import Core

@Suite("Goals in a sentence")
struct GoalTextTests {
    @Test func theFirstLetterIsLowercased() {
        #expect(GoalText.inSentence("Sleep better") == "sleep better")
        #expect(GoalText.inSentence("Call Mom on Sundays") == "call Mom on Sundays")
        #expect(GoalText.inSentence("learn guitar") == "learn guitar")
    }

    @Test func namesAndShortFormsStay() {
        #expect(GoalText.inSentence("TV less") == "TV less")
        #expect(GoalText.inSentence("McDonald's less often") == "McDonald's less often")
        #expect(GoalText.inSentence("I'd like to read more") == "I'd like to read more")
    }

    @Test func theSentenceBringsItsOwnEnding() {
        #expect(GoalText.inSentence("  Read more.  ") == "read more")
        #expect(GoalText.inSentence("Run a 5k!") == "run a 5k")
        #expect(GoalText.inSentence("...") == "")
    }
}
