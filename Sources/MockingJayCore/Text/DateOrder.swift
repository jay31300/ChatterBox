import Foundation

/// Clean-up models trained on American text turn "the fifth of March" into "March 5".
/// This puts the day first again, but only where the speaker said it that way round.
public enum DateOrder {
    private static let months = "January|February|March|April|May|June|July|August|September|October|November|December"
    private static let spokenDay = "\\d{1,2}(?:st|nd|rd|th)?|first|second|third|fourth|fifth|sixth|seventh|eighth|ninth"
        + "|tenth|eleventh|twelfth|[a-z]+teenth|twentieth|thirtieth"

    public static func restore(_ text: String, spoken: String) -> String {
        // Most dictations have no date, so avoid building the expressions for them.
        guard let written = try? NSRegularExpression(pattern: "\\b(\(months)) (\\d{1,2})(st|nd|rd|th)?\\b(,? \\d{4}\\b)?"),
              written.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil else { return text }
        var result = text
        for match in written.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            guard let whole = Range(match.range, in: text), let month = Range(match.range(at: 1), in: text),
                  let day = Range(match.range(at: 2), in: text) else { continue }
            let said = "\\b(?:\(spokenDay))(?: of)? \(text[month])\\b"
            guard spoken.range(of: said, options: [.regularExpression, .caseInsensitive]) != nil else { continue }
            var date = "\(text[day]) \(text[month])"
            if let year = Range(match.range(at: 4), in: text) { date += " " + text[year].suffix(4) }
            result.replaceSubrange(whole, with: date)
        }
        return result
    }
}
