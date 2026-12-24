import Foundation

/// A language model that writes text. The app wraps Apple's on-device model; tests use fakes.
public protocol LetterModel: Sendable {
    /// Writes a reply to `prompt`, following `instructions`.
    ///
    /// A throw counts as one failed attempt in ``LetterMaker/make(_:context:model:placesIn:)``.
    func write(instructions: String, prompt: String) async throws -> String
}

/// Asks a model for a letter, tidies it and checks it, a few times if needed.
public enum LetterMaker {
    /// The most times ``LetterMaker/make(_:context:model:placesIn:)`` asks the model for one letter.
    public static let attempts = 3

    /// A letter the checks turned down, and why.
    public struct Rejection: Sendable, Equatable {
        /// The letter, after ``LetterCheck/tidy(_:signatures:)``.
        public let letter: String
        /// What the checks found.
        public let problems: [LetterCheck.Problem]
    }

    /// What came of asking for a letter.
    public enum Outcome: Sendable, Equatable {
        /// A letter that passed every check.
        case made(String)
        /// Every attempt broke a rule, in order.
        case rejected([Rejection])
        /// The model failed every time, for example because the device got busy.
        case failed
        /// No model on this device, or it's switched off.
        case noModel

        /// The letter, if one was made.
        public var letter: String? {
            if case .made(let letter) = self { letter } else { nil }
        }
    }

    /// Asks `model` for a letter until one passes the checks, at most ``LetterMaker/attempts`` times.
    ///
    /// Each reply is tidied with ``LetterCheck/tidy(_:signatures:)``, then checked with
    /// ``LetterCheck/problems(in:context:)``.
    ///
    /// - Parameters:
    ///   - prompt: what to tell the model.
    ///   - context: the place and the letters not to repeat. The prompt's examples are added to them.
    ///   - model: the model to ask, or nil if there's none, which gives ``LetterMaker/Outcome/noModel``.
    ///   - placesIn: finds place names in a letter, if the app has a tagger for that.
    public static func make(
        _ prompt: LetterPrompt,
        context: LetterCheck.Context,
        model: (any LetterModel)?,
        placesIn: @Sendable (String) -> [String] = { _ in [] }
    ) async -> Outcome {
        guard let model else { return .noModel }
        var context = context
        context.earlier += prompt.examples
        var rejections: [Rejection] = []
        for _ in 0..<attempts {
            guard let reply = try? await model.write(instructions: prompt.instructions, prompt: prompt.prompt) else { continue }
            let letter = LetterCheck.tidy(reply)
            context.taggedPlaces = placesIn(letter)
            let problems = LetterCheck.problems(in: letter, context: context)
            if problems.isEmpty { return .made(letter) }
            rejections.append(Rejection(letter: letter, problems: problems))
        }
        return rejections.isEmpty ? .failed : .rejected(rejections)
    }

    /// SPEC §7's order: a generated letter that passed, otherwise the written one.
    public static func choose(generated: String?, written: String?) -> String? {
        generated ?? written
    }
}

extension LetterCheck.Context {
    /// The checks for a letter from `place`: every other place in the catalog, by name and country.
    public init(place: Place, catalog: PlaceCatalog, recent: [String]) {
        let others = catalog.places.filter { $0.id != place.id }.flatMap { [$0.name, $0.country] }
        self.init(fact: place.fact, placeName: place.name, country: place.country, otherPlaces: others, earlier: Array(recent.suffix(LetterCheck.recentKept)))
    }
}
