import Foundation

/// What the model is told to write one traveler's letter from one place: the traveler's voice, up to 5
/// written examples, and the place's one checked fact (SPEC §7). The time back is never in it.
/// English only, like the app so far.
public struct LetterPrompt: Sendable, Equatable {
    /// The instructions: who the traveler is and the rules for the postcard.
    public let instructions: String
    /// The request: the examples, the place and its fact.
    public let prompt: String
    /// The written letters shown to the model. A generated letter mustn't copy one.
    public let examples: [String]

    /// The most examples a prompt shows.
    public static let exampleCount = 5

    /// The prompt for `traveler`'s letter from `place`.
    ///
    /// The examples are the traveler's written letters from other ready places in `catalog`, then lines
    /// from the designs, picked the same way every time for this place. Never this place's own letter.
    public init(traveler: Traveler, place: Place, catalog: PlaceCatalog) {
        let name = Self.name(traveler)
        examples = Self.pickExamples(for: traveler, leavingOut: place, catalog: catalog)
        instructions = """
            You are \(name). \(Self.voice(traveler)) You're on a trip, writing a very short postcard home to a friend.
            Write as \(name), in the first person. One to three short sentences, under 140 characters in all.
            Say what you did or noticed there, built on the one fact you're given. Don't recite the fact like a guidebook.
            Add nothing else about the place: no weather, food, history, records or numbers beyond the fact. Name no other places.
            Plain words, dry and a little funny. No greeting, no signature, no hashtags, no blanks to fill in.
            Don't mention time, hours, phones or apps. Never make the friend feel guilty.
            Reply with the postcard text only.
            """
        prompt = """
            Postcards \(name) wrote from other places, for the voice only:
            \(examples.map { "- \($0)" }.joined(separator: "\n"))

            Now you're in \(place.name), \(place.country).
            The fact: \(place.fact)

            Write the postcard.
            """
    }

    static func name(_ traveler: Traveler) -> String {
        switch traveler {
        case .penny: "Penny"
        case .walt: "Walt"
        case .dot: "Dot"
        }
    }

    /// From the handoff's guide to the travelers' voices.
    static func voice(_ traveler: Traveler) -> String {
        switch traveler {
        case .penny: "Penny is a small envelope with legs. She is earnest and counts things."
        case .walt: "Walt is a pigeon. He knows a shortcut, and it always goes past a bakery."
        case .dot: "Dot is a snail. She is slow and content."
        }
    }

    /// Lines from the designs, for travelers with few place letters written so far.
    static func designLines(_ traveler: Traveler) -> [String] {
        switch traveler {
        case .penny: []
        case .walt: ["Knows a shortcut. It always goes past the bakery.", "You play any guitar? I hum."]
        case .dot: ["Left yesterday. Nearly at the gate. Having a lovely time."]
        }
    }

    /// The traveler's written letters from other ready places, then lines from the designs, picked the
    /// same way every time for this place. Never this place's own letter, which the model would copy.
    static func pickExamples(for traveler: Traveler, leavingOut place: Place, catalog: PlaceCatalog) -> [String] {
        let letters = catalog.ready.filter { $0.id != place.id }.compactMap { $0.letter(from: traveler) }
        let pool = letters + designLines(traveler)
        return Array(Seeded.shuffled(pool, seed: Seeded.hash("examples#\(place.id)")).prefix(exampleCount))
    }
}
