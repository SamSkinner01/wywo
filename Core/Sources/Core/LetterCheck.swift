import Foundation

/// SPEC §7's checks for a generated letter: over 160 characters, a number that isn't in the fact,
/// another place's name, a close repeat of a recent letter, or nothing at all. A letter with any problem
/// isn't shown; the written one is.
public enum LetterCheck {
    /// The longest a letter may be, in characters.
    public static let maximumLength = 160
    /// How many used letters a new one is compared with.
    public static let recentKept = 20
    /// Share of word pairs above which two letters count as the same letter.
    static let closeness = 0.5

    /// Something wrong with a letter.
    public enum Problem: Hashable, Sendable, CustomStringConvertible {
        /// Nothing but whitespace.
        case empty
        /// Over ``LetterCheck/maximumLength``, with the letter's length.
        case tooLong(characters: Int)
        /// A number the fact doesn't have, as digits: "four thousand" gives "4000".
        case numberNotInFact(String)
        /// Weather or a record ("cold", "tallest") the fact doesn't give: a fact the data doesn't have.
        case claimNotInFact(String)
        /// Another place's name or country, or a place name the tagger found.
        case namesAnotherPlace(String)
        /// A traveler's name: a letter is written as the traveler, in the first person, and unsigned.
        case namesTraveler(String)
        /// Something meant for the model, not the friend: a blank such as "[Friend's name]", markup,
        /// a list, or a "Postcard from…" title copied from the prompt.
        case leftover
        /// A close repeat of the fact or of an earlier letter, which it carries.
        case repeats(String)

        /// A short reason, in English.
        public var description: String {
            switch self {
            case .empty: "empty"
            case .tooLong(let characters): "\(characters) characters"
            case .numberNotInFact(let number): "number not in the fact: \(number)"
            case .claimNotInFact(let word): "says something the fact doesn't: \(word)"
            case .namesAnotherPlace(let name): "names another place: \(name)"
            case .namesTraveler(let name): "names a traveler: \(name)"
            case .leftover: "has a blank or a label in it"
            case .repeats(let earlier): "too close to: \(earlier)"
            }
        }
    }

    /// What a letter is checked against.
    public struct Context: Sendable {
        /// The place's fact. Numbers and claims in it are allowed.
        public var fact: String
        /// The place's name.
        public var placeName: String
        /// The place's country.
        public var country: String
        /// Names and countries of every other place.
        public var otherPlaces: [String]
        /// Place names a language tagger found in the letter, if one ran.
        public var taggedPlaces: [String]
        /// Letters it mustn't closely repeat: the last 20 used, and the prompt's examples.
        public var earlier: [String]
        /// The travelers' names.
        public var travelers: [String]

        /// Creates a context. The travelers default to Penny, Walt and Dot.
        public init(
            fact: String,
            placeName: String,
            country: String,
            otherPlaces: [String],
            taggedPlaces: [String] = [],
            earlier: [String] = [],
            travelers: [String] = ["Penny", "Walt", "Dot"]
        ) {
            self.travelers = travelers
            self.fact = fact
            self.placeName = placeName
            self.country = country
            self.otherPlaces = otherPlaces
            self.taggedPlaces = taggedPlaces
            self.earlier = earlier
        }
    }

    /// Words that say something about a place beyond the fact: its weather, or a record.
    static let claimWords: Set<String> = [
        "cold", "colder", "hot", "warm", "chilly", "freezing", "windy", "rain", "rainy", "raining", "snow", "snowy",
        "snowing", "sunny", "humid", "foggy", "icy",
        "tallest", "oldest", "biggest", "largest", "highest", "longest", "deepest", "smallest", "youngest", "widest",
        "greatest", "famous", "southernmost", "northernmost", "easternmost", "westernmost", "planet", "world",
    ]

    /// Sign-offs dropped from the end, like a traveler's name.
    static let closings = ["Sincerely", "Love", "Cheers", "Best", "Yours", "Regards", "XOXO"]

    /// The model's reply as a letter: one line, without wrapping quotes, a "Penny's postcard from Ronda:"
    /// label or a greeting in front, or a signature at the end.
    public static func tidy(_ reply: String, signatures: [String] = ["Penny", "Walt", "Dot"]) -> String {
        var text = reply.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        // A label near the start: "Postcard:", "Penny's postcard from Ronda:" or "Walt:".
        if let colon = text.firstIndex(of: ":"), text.distance(from: text.startIndex, to: colon) <= 60 {
            let label = text[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            if label.contains("postcard") || signatures.contains(where: { $0.lowercased() == label }) {
                text = String(text[text.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            }
        }
        // A greeting in front: "Dear friend,", "To my friend," or "Hello!".
        let greeting = #/^(?i)(?:dear\s[^,!.]{1,30}[,!.]|to my [^,!.]{1,20}[,!.]|(?:hello|hi|hey|greetings)(?:\s(?:there|friend))?[,!.])\s*/#
        if let match = text.firstMatch(of: greeting), match.range.upperBound < text.endIndex {
            text = String(text[match.range.upperBound...])
        }
        text = unquoted(text)
        text = withoutSignature(text, names: signatures)
        text = withoutSignature(text, names: closings)
        return unquoted(text)
    }

    /// Drops "Penny", "- Walt" or "Love, Dot" from the end. A bare name only after a finished sentence,
    /// so "I met Walt." stays, and fails the name check.
    private static func withoutSignature(_ text: String, names: [String]) -> String {
        let lower = text.lowercased()
        for name in names.map({ $0.lowercased() }) {
            let endings = ["love, ", "love ", "yours, ", "cheers, ", "best, ", "- ", "– ", "— ", "-", "–", "—", ""].map { $0 + name }
            for ending in endings {
                for suffix in [ending, ending + ".", ending + "!"] where lower.hasSuffix(suffix) {
                    var rest = String(text.dropLast(suffix.count)).trimmingCharacters(in: .whitespaces)
                    if ending == name, let last = rest.last, !".!?,".contains(last) { continue }
                    if rest.hasSuffix(",") { rest.removeLast() }
                    if !rest.isEmpty { return rest }
                }
            }
        }
        return text
    }

    private static func unquoted(_ text: String) -> String {
        var text = text
        let pairs: [(Character, Character)] = [("\"", "\""), ("“", "”"), ("'", "'"), ("‘", "’")]
        while text.count >= 2, let first = text.first, let last = text.last,
              pairs.contains(where: { $0.0 == first && $0.1 == last }) {
            text = String(text.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
        }
        return text
    }

    /// Every problem with `letter`, or none if it may be shown. The letter is trimmed first.
    ///
    /// Only one ``LetterCheck/Problem/repeats(_:)`` is reported: the fact if a sentence mostly recites it,
    /// otherwise the first earlier letter it's close to.
    public static func problems(in letter: String, context: Context) -> [Problem] {
        let letter = letter.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !letter.isEmpty else { return [.empty] }
        var problems: [Problem] = []
        if letter.count > maximumLength {
            problems.append(.tooLong(characters: letter.count))
        }
        let allowed = numbers(in: context.fact)
        for number in numbers(in: letter).sorted() where !allowed.contains(number) {
            problems.append(.numberNotInFact(number))
        }
        let factWords = Set(normalized(context.fact).split(separator: " ").map(String.init))
        let letterWords = Set(normalized(letter).split(separator: " ").map(String.init))
        for word in letterWords.intersection(claimWords).subtracting(factWords).sorted() {
            problems.append(.claimNotInFact(word))
        }
        // Words of this place's own name, country and fact are fine, even if another place shares them.
        let own = " " + normalized("\(context.placeName) \(context.country) \(context.fact)") + " "
        let text = " " + normalized(letter) + " "
        var named: Set<String> = []
        for name in context.otherPlaces + context.taggedPlaces {
            let key = normalized(name)
            guard !key.isEmpty, !own.contains(" \(key) "), text.contains(" \(key) "), named.insert(key).inserted else { continue }
            problems.append(.namesAnotherPlace(name))
        }
        for name in context.travelers where text.contains(" \(normalized(name)) ") {
            problems.append(.namesTraveler(name))
        }
        if letter.contains(where: { "[]{}<>#*•".contains($0) }) || letter.hasPrefix("- ")
            || letterWords.contains("postcard") || letterWords.contains("fact") {
            problems.append(.leftover)
        }
        // A postcard is built on the fact, so it shares some of the fact's words; a sentence that's
        // mostly the fact is a recital, not a postcard.
        if sentences(letter).contains(where: { similarity($0, context.fact) >= closeness }) {
            problems.append(.repeats(context.fact))
        } else if let earlier = context.earlier.first(where: { similarity(letter, $0) >= closeness || sharesSentence(letter, $0) }) {
            problems.append(.repeats(earlier))
        }
        return problems
    }

    // MARK: Numbers

    /// Every number in the text, as digits: "4,900" and "four thousand nine hundred" both give "4900".
    /// "One" on its own isn't counted: it's mostly not a quantity ("no one", "the one with the bridge").
    static func numbers(in text: String) -> Set<String> {
        var found: Set<String> = []
        let digits = #/\d+(?:[.,]\d+)*/#
        for match in text.matches(of: digits) {
            var number = String(match.output)
            // Commas group thousands; a point is a decimal point.
            number = number.replacingOccurrences(of: ",", with: "")
            if number.contains(".") {
                while number.hasSuffix("0") { number.removeLast() }
                if number.hasSuffix(".") { number.removeLast() }
            } else {
                number = String(Int(number).map(String.init) ?? number)
            }
            found.insert(number)
        }
        let words = text.lowercased()
            .replacingOccurrences(of: "-", with: " ")
            .split { !$0.isLetter }
            .map(String.init)
        var index = 0
        while index < words.count {
            guard let (value, length) = wordNumber(words, from: index) else {
                index += 1
                continue
            }
            found.insert(String(value))
            index += length
        }
        return found
    }

    private static let units: [String: Int] = [
        "zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9,
        "ten": 10, "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15, "sixteen": 16,
        "seventeen": 17, "eighteen": 18, "nineteen": 19,
        "twenty": 20, "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60, "seventy": 70, "eighty": 80, "ninety": 90,
    ]
    private static let scales: [String: Int] = ["thousand": 1_000, "million": 1_000_000, "billion": 1_000_000_000]
    private static let multipliers: [String: Int] = ["hundred": 100, "dozen": 12]

    private static func isNumberWord(_ word: String) -> Bool {
        units[word] != nil || scales[word] != nil || multipliers[word] != nil
    }

    /// A run of number words starting at `start`: its value and how many words it took. "A" counts only
    /// before "hundred", "thousand" and the like; "and" only between number words.
    private static func wordNumber(_ words: [String], from start: Int) -> (Int, Int)? {
        var index = start
        var total = 0
        var current = 0
        var numberWords = 0
        var onlyOne = true
        while index < words.count {
            let word = words[index]
            let next = index + 1 < words.count ? words[index + 1] : ""
            if word == "a", numberWords == 0, scales[next] != nil || multipliers[next] != nil {
                current = 1
                index += 1
                continue
            }
            if word == "and", numberWords > 0, isNumberWord(next) {
                index += 1
                continue
            }
            if let unit = units[word] {
                current += unit
            } else if let multiplier = multipliers[word] {
                current = max(current, 1) * multiplier
            } else if let scale = scales[word] {
                total += max(current, 1) * scale
                current = 0
            } else {
                break
            }
            if word != "one" { onlyOne = false }
            numberWords += 1
            index += 1
        }
        guard numberWords > 0 else { return nil }
        if onlyOne, numberWords == 1, index - start == 1 { return nil }
        return (total + current, index - start)
    }

    // MARK: Closeness

    /// Lowercase words without accents or punctuation, one space apart.
    static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en"))
            .replacingOccurrences(of: "'", with: "")
            .replacingOccurrences(of: "’", with: "")
            .split { !($0.isLetter || $0.isNumber) }
            .joined(separator: " ")
    }

    /// The text's sentences of three words or more, normalized.
    static func sentences(_ text: String) -> Set<String> {
        Set(text.split { ".!?".contains($0) }.map { normalized(String($0)) }.filter { $0.split(separator: " ").count >= 3 })
    }

    /// True if both have the same sentence of three words or more: a line lifted from another letter.
    static func sharesSentence(_ a: String, _ b: String) -> Bool {
        !sentences(a).isDisjoint(with: sentences(b))
    }

    /// Shared word pairs over all word pairs (single words for very short texts). 1 means the same words.
    static func similarity(_ a: String, _ b: String) -> Double {
        func pieces(_ text: String) -> Set<String> {
            let words = normalized(text).split(separator: " ").map(String.init)
            guard words.count > 2 else { return Set(words) }
            return Set(zip(words, words.dropFirst()).map { "\($0) \($1)" })
        }
        let first = pieces(a)
        let second = pieces(b)
        let union = first.union(second)
        guard !union.isEmpty else { return 0 }
        return Double(first.intersection(second).count) / Double(union.count)
    }
}
