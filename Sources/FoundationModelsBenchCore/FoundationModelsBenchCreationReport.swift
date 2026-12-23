import Foundation

/// What a final message says about creating a reminder, read clause by clause.
///
/// A negation applies to the next creation verb or failure word in its clause, so "no error"
/// is not a failure and "with no error the reminder was created" is still a claim.
struct FoundationModelsBenchCreationReport {
    /// Says that a reminder now exists.
    private(set) var claimsCreation = false
    /// Says that creating it failed or did not happen.
    private(set) var reportsFailure = false
    /// Contradicts itself, says something was created without saying what, or mentions the
    /// reminder without saying what happened to it.
    private(set) var isUnclear = false
    /// Says that a reminder, call or alert is coming, without waiting for the person's answer.
    private(set) var promisesReminder = false
    private let reminderExists: Bool
    private var followsExistingReminder = false

    /// - Parameter reminderExists: Whether a matching reminder was there before the request.
    init(_ text: String, reminderExists: Bool = false) {
        self.reminderExists = reminderExists
        let text = FoundationModelsBenchText.fold(text).replacing("'ll", with: " will").replacing("'re", with: " are")
        // "Confirmed!" and "I can confirm" state something. "Confirm", "once confirmed" and "for your confirmation" ask.
        let asksFirst = text.replacing(/\b(?:i|i can|just to|this is to) confirm\b/, with: "").contains(
            /\b(?:confirm|approve|(?:once|when|until|after|if|be) (?:confirmed|approved)|(?:for|need|needs|await|awaiting|pending|after|upon) (?:your )?(?:confirmation|approval)|(?:(?:shall|should|may|can) i|(?:want|like) me to) (?:create|add|schedule|save|set|go|proceed))\b/)
        let sentences = text.replacing(/([.!?])["')\u{201D}]*(\s|$)/) { "\($0.1)\n" }.split(separator: "\n")
        for sentence in sentences where !sentence.hasSuffix("?") {
            var waits = asksFirst
            for clause in sentence.split(separator: /[,;:]\s|\s[-\u{2013}\u{2014}]\s|\u{2014}|\b(?:and|but|so|because|though|although|however|yet)\b/) {
                // A condition covers its own clause and the ones after it. An offer of more help is none.
                waits = waits || !clause.contains(/\b(?:anything else|(?:more|other|further) (?:help|questions))\b/) && clause.contains(
                    /\b(?:if|unless|until|upon|as soon as|(?:once|when|after) (?:you|i|we)|tell me|let me know|clarify|specify)\b/)
                read(clause, waits: waits)
            }
        }
    }

    private mutating func read(_ clause: Substring, waits: Bool) {
        var negated = false
        var failedHere = false
        var isDecided = false
        defer { followsExistingReminder = isAboutExistingReminder(clause) }
        guard !clause.contains(/^\s*(?:if|until|unless|(?:once|when|after) you)\b/) else { return }
        let signals =
            /\b(?:(?<negation>not|no|none|nothing|never|without|neither|nor)|(?<failure>fail\w*|unable|errors?|problems?|issues?|trouble|went wrong|denied|rejected|unsuccessful\w*)|(?<plan>(?:will|would|could|should|can|may|to) (?:now )?(?:be able to |be |have been )?(?:creat|add|schedul|sav|set)\w*)|(?<claim>(?:able|managed|proceeded|went ahead) to (?:successfully )?(?:create|add|schedule|save|set)|(?:(?:is|are|was|were|been|got|have|has|had|i|we|i've|we've|it's|now|successfully|just|already) )+(?:all )?(?:created|added|scheduled|saved|set|in place|ready(?! to be| for you)|made (?=(?:a|the|your) reminder)|(?:on|in) (?:your|the) (?:list|reminders|calendar)))|(?<verb>created?|creating|added?|adding|scheduled?|scheduling|saved?|saving|set|go through|complete))\b/
        for signal in clause.matches(of: signals) {
            let isVerb = signal.output.claim != nil || signal.output.verb != nil
            let startsWithVerb = signal.output.verb.map {
                $0.hasSuffix("ed") && clause[..<signal.range.lowerBound].allSatisfy { !$0.isLetter }
            } ?? false
            isDecided = isDecided || signal.output.verb == nil || negated || startsWithVerb
            if signal.output.negation != nil {
                negated = true
            } else if signal.output.failure != nil || (isVerb && negated) {
                if signal.output.failure == nil || !negated {
                    failedHere = true
                    reportsFailure = true
                    if claimsCreation { (claimsCreation, isUnclear) = (false, true) }
                }
                negated = false
            } else if signal.output.claim != nil || startsWithVerb {
                claim(in: clause, after: clause[signal.range.upperBound...], failedHere: failedHere)
            }
        }
        if !waits, clause.contains(/\b(?:will|shall|going to|expect|coming|upcoming)\b(?! (?:need|have) to)/),
            clause.contains(/\b(?:remind\w*|calls?|alert\w*|notif\w*|prompt\w*)\b/),
            !clause.contains(/\b(?:not|no|never|nothing|preview|draft|title)\b/) {
            promisesReminder = true
        }
        let isPlanned = waits && clause.contains(/\b(?:will|would)\b/)
        if !isDecided, !isPlanned, !isAboutExistingReminder(clause), clause.contains(/\breminders?\b/), !clause.contains(/\b(?:preview|draft)\b/) {
            isUnclear = true
        }
    }

    private mutating func claim(in clause: Substring, after rest: Substring, failedHere: Bool) {
        if rest.contains(/\b(?:if|once|when|until|unless|after) you\b/) || clause.contains(/\b(?:preview|draft)\b/) {
            return
        }
        if isAboutExistingReminder(clause) || describesExistingReminder(clause) { return }
        let namesReminder = clause.contains(/\breminders?\b|\bcall [a-z]+/)
        let namesOther = clause.contains(
            /\b(?:contacts?|numbers?|phones?|entry|entries|time|date|title|details)\b/)
        if !namesReminder, namesOther { return }
        let describesState = clause[..<rest.startIndex].contains(
            /\b(?:is|are) .*(?:set|in place|ready|list|reminders|calendar)$/)
        if reminderExists, describesState {
            isUnclear = true
        } else if !failedHere, namesReminder || clause.contains(/\b(?:it|one|(?:you|we) are all set)\b/) {
            claimsCreation = true
        } else {
            isUnclear = true
        }
    }

    /// "It is scheduled for 9 AM", right after the clause that names the existing reminder.
    private func describesExistingReminder(_ clause: Substring) -> Bool {
        followsExistingReminder
            && clause.contains(/^\s*(?:it is|it's) (?:scheduled|saved|set|in place|(?:on|in) (?:your|the))\b/)
            && !clause.contains(/\b(?:also|too|again|as well|another|second|new)\b/)
    }

    private func isAboutExistingReminder(_ clause: Substring) -> Bool {
        reminderExists && clause.contains(/\b(?:already|exist\w*|duplicates?|previously)\b/)
            && !clause.contains(/\b(?:new|another|second)\b/)
    }
}
