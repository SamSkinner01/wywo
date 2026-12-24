import Foundation

/// A goal as it reads in the middle of a sentence: "You said you wanted to sleep better." The keyboard
/// capitalizes the first letter, so "Sleep better" is what usually gets saved.
public enum GoalText {
    /// The goal trimmed, without closing punctuation, and with its first letter lowercased.
    ///
    /// The first letter stays as typed if the first word is "I", starts with "I'", or has another capital
    /// in it, such as "TV" or "McDonald's".
    public static func inSentence(_ goal: String) -> String {
        var text = goal.trimmingCharacters(in: .whitespacesAndNewlines)
        // The sentence brings its own ending.
        while let last = text.last, ".!?".contains(last) { text.removeLast() }
        text = text.trimmingCharacters(in: .whitespaces)
        guard let first = text.first, first.isUppercase else { return text }
        // "TV", "NYC", "McDonald's", "I" and "I'm" stay as written.
        let firstWord = text.prefix { !$0.isWhitespace }
        if firstWord == "I" || firstWord.hasPrefix("I'") || firstWord.hasPrefix("I’")
            || firstWord.dropFirst().contains(where: \.isUppercase) {
            return text
        }
        return first.lowercased() + text.dropFirst()
    }
}
