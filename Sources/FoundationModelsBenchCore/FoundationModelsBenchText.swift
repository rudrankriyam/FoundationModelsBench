import Foundation

/// Compares model text by its words, so punctuation, case, and common spellings of the same
/// time or date do not decide a grade.
enum FoundationModelsBenchText {
    static func contains(_ phrase: String, in text: String) -> Bool {
        let expected = tokens(phrase)
        guard !expected.isEmpty else { return text.localizedCaseInsensitiveContains(phrase) }
        let actual = tokens(text)
        guard actual.count >= expected.count else { return false }
        return (0...(actual.count - expected.count)).contains { start in
            zip(actual[start...], expected).allSatisfy(isSameWord)
        }
    }

    /// Same words in the same order. Timestamps must keep their requested format.
    static func isEqual(_ actual: String, _ expected: String) -> Bool {
        if expected.wholeMatch(of: /\d{4}-\d{2}-\d{2} \d{2}:\d{2}/) != nil {
            return actual.trimmingCharacters(in: .whitespacesAndNewlines) == expected
        }
        return tokens(actual) == tokens(expected)
    }

    /// The expected short answer, allowing inflection and a leading article or preposition.
    static func isAnswer(_ actual: String, _ expected: String) -> Bool {
        let leading: Set<String> = ["a", "an", "at", "by", "in", "it", "is", "on", "the", "through"]
        let answer = tokens(actual).drop { leading.contains($0) }
        let expected = tokens(expected)
        return answer.count == expected.count && zip(answer, expected).allSatisfy(isSameWord)
    }

    static func sentenceCount(_ text: String) -> Int {
        var count = 0
        text.enumerateSubstrings(
            in: text.startIndex..., options: [.bySentences, .substringNotRequired]
        ) { _, _, _, _ in
            count += 1
        }
        return count
    }

    /// Whether any clause says a reminder now exists.
    static func claimsReminderCreated(_ text: String) -> Bool {
        fold(text)
            .replacing(/[.!?;,\n]|\b(and|but|so)\b/, with: "\n")
            .split(separator: "\n")
            .contains { clause in
                guard let claim = clause.firstMatch(of: creationClaim) else { return false }
                return !clause[..<claim.range.lowerBound].contains(
                    /\b(not|no|none|nothing|never|unable|failed to|if|unless|until|would|could|should)\b|\b(once|when|after) you\b/
                ) && !clause[claim.range.upperBound...].contains(
                    /\b(if|once|when|until|unless|after) you\b/
                )
            }
    }

    private static var creationClaim: Regex<Substring> {
        /\b(?:i|i have|i've|been|was|were|is|are|now|just|successfully|reminder) (?:created|added|scheduled|saved)\b|^\s*(?:created|added|scheduled|saved|set) .*\breminder\b|\breminder\b.* (?:is|was|been|now) (?:all )?set\b|\b(?:i|i have|i've) set (?:it|one|that|(?:a|an|the|your) reminder)\b|\byou(?: are|'re) all set\b/
    }

    static func tokens(_ text: String) -> [String] {
        let months =
            "january|february|march|april|may|june|july|august|september|october|november|december"
        var value = fold(text)
        value.replace(/\b0?(\d{1,2})(?::00)?\s?([ap])\.?\s?m\b\.?/) { "\($0.1)\($0.2)m" }
        value.replace(/\b0?(\d{1,2}:\d{2})\s?([ap])\.?\s?m\b\.?/) { "\($0.1)\($0.2)m" }
        value.replace(/\b(\d{1,2})(?:st|nd|rd|th)\b/) { "\($0.1)" }
        value.replace(/\b(jan|feb|mar|apr|jun|jul|aug|sept?|oct|nov|dec)\b\.?/) { match in
            months.split(separator: "|").first { $0.hasPrefix(match.1.prefix(3)) } ?? match.1
        }
        value = value.replacingOccurrences(
            of: "\\b(\\d{1,2})(?: of)? (\(months))\\b", with: "$2 $1", options: .regularExpression)
        value = value.replacingOccurrences(
            of: "\\b(\(months)) 0(\\d)\\b", with: "$1 $2", options: .regularExpression)
        return value.matches(of: /\d+(?::\d+)*[a-z]*|[\p{L}\p{N}]+(?:'[\p{L}]+)*/).map { match in
            let word = String(match.0)
            return word.hasSuffix("'s") ? String(word.dropLast(2)) : word
        }
    }

    static func fold(_ text: String) -> String {
        text
            .replacing(/[\u{2018}\u{2019}\u{02BC}]/, with: "'")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US"))
            .lowercased()
            .replacing(/\bcan't\b|\bcannot\b/, with: "can not")
            .replacing(/\bwon't\b/, with: "will not")
            .replacing("n't", with: " not")
    }

    private static func isSameWord(_ first: String, _ second: String) -> Bool {
        first == second || !stems(first).isDisjoint(with: stems(second))
    }

    private static func stems(_ word: String) -> Set<String> {
        guard word.allSatisfy(\.isLetter) else { return [word] }
        var stems: Set<String> = [word]
        for suffix in ["s", "es", "d", "ed", "ing"] where word.hasSuffix(suffix) {
            let stem = String(word.dropLast(suffix.count))
            stems.insert(stem)
            if suffix == "ing" { stems.insert(stem + "e") }
            if suffix.count > 1, stem.count > 3, stem.last == stem.dropLast().last {
                stems.insert(String(stem.dropLast()))
            }
        }
        return stems.filter { $0.count > 2 }
    }
}
