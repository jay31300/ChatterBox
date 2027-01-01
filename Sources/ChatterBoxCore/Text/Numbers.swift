import Foundation

/// A number as meant, however it was said or written.
struct NumberItem: Sendable, Equatable {
    var value: String
    /// Currency, percent or am/pm. Changing it changes the meaning.
    var unit: String
    /// Word positions covered.
    var words: Range<Int>
    /// "one" and "first" are often not quantities, so losing or adding them alone is allowed.
    var soft: Bool
    /// "twelve fifty" may also be written as the price 12.50.
    var asPrice: String? = nil

    var key: String { value + unit }
}

enum NumberParser {
    private static let units: [String: Int] = [
        "zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8,
        "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15,
        "sixteen": 16, "seventeen": 17, "eighteen": 18, "nineteen": 19,
    ]
    private static let tens: [String: Int] = [
        "twenty": 20, "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60, "seventy": 70, "eighty": 80, "ninety": 90,
    ]
    private static let ordinals: [String: Int] = [
        "first": 1, "second": 2, "third": 3, "fourth": 4, "fifth": 5, "sixth": 6, "seventh": 7, "eighth": 8,
        "ninth": 9, "tenth": 10, "eleventh": 11, "twelfth": 12, "thirteenth": 13, "fourteenth": 14,
        "fifteenth": 15, "sixteenth": 16, "seventeenth": 17, "eighteenth": 18, "nineteenth": 19,
        "twentieth": 20, "thirtieth": 30,
    ]
    private static let scales: [String: Int] = ["thousand": 1_000, "million": 1_000_000, "billion": 1_000_000_000]

    static func isNumberWord(_ lower: String) -> Bool {
        lower.split(separator: "-").allSatisfy {
            let w = String($0)
            return units[w] != nil || tens[w] != nil || w == "hundred" || scales[w] != nil
        }
    }

    /// Digits, perhaps with an ordinal ending.
    private static func isFigure(_ part: String) -> Bool {
        let digits = part.prefix { $0.isNumber }
        return !digits.isEmpty && ["", "st", "nd", "rd", "th"].contains(String(part.dropFirst(digits.count)))
    }

    private struct Token {
        var text: String
        var word: Int
        var after: String
    }

    static func parse(_ s: Segmented) -> [NumberItem] {
        var tokens: [Token] = []
        for (i, word) in s.words.enumerated() {
            let lower = word.lower
            let parts = lower.split(separator: "-").map(String.init)
            if parts.count > 1 && parts.allSatisfy({ isNumberWord($0) || ordinals[$0] != nil || isFigure($0) }) {
                // "4-18" is a range or a score, but "555-1234" is one number.
                let range = parts.allSatisfy { $0.first?.isNumber == true && $0.prefix { $0.isNumber }.count < 3 }
                for (k, part) in parts.enumerated() {
                    let joint = range ? "–" : "-"
                    tokens.append(Token(text: part, word: i, after: k == parts.count - 1 ? word.after : joint))
                }
            } else {
                tokens.append(Token(text: lower, word: i, after: word.after))
            }
        }

        var items: [NumberItem] = []
        var joinable = false
        var i = 0
        while i < tokens.count {
            var clock: String?
            var start = i
            if i + 2 < tokens.count, tokens[i].text == "half" || tokens[i].text == "quarter",
               tokens[i + 1].text == "past" || tokens[i + 1].text == "to", let hour = one(tokens, i + 2),
               let h = Int(hour.value), (1...12).contains(h) {
                if tokens[i + 1].text == "past" {
                    clock = "\(h)\(tokens[i].text == "half" ? "30" : "15")"
                } else if tokens[i].text == "quarter" {
                    clock = "\(h == 1 ? 12 : h - 1)45"
                }
            }
            if clock != nil { start = i + 2 }

            guard var number = one(tokens, start) else {
                joinable = false
                i += 1
                continue
            }
            var end = number.end
            if let clock { number.value = clock; number.soft = false }

            var unit = ""
            let gapBefore = start == 0 ? s.lead : tokens[start - 1].after
            if let symbol = gapBefore.last, "$£€¥".contains(symbol) { unit = String(symbol) }
            unit += number.suffix
            // A minus sign is part of the figure, whether typed or spoken.
            if gapBefore.last == "-" && (gapBefore.dropLast().last?.isWhitespace ?? (start == 0))
                || start > 0 && (tokens[start - 1].text == "minus" || tokens[start - 1].text == "negative") {
                unit = "-" + unit
            }
            let tail = tokens[end - 1].after
            if tail.first == "%" { unit = "%" }
            if tail.first == " " && end < tokens.count {
                switch tokens[end].text {
                case "dollars", "dollar", "bucks": unit = "$"; end += 1
                case "pounds", "pound": unit = "£"; end += 1
                case "euros", "euro": unit = "€"; end += 1
                case "cents", "cent": unit = "c"; end += 1
                case "percent": unit = "%"; end += 1
                case "per" where end + 1 < tokens.count && tokens[end + 1].text == "cent": unit = "%"; end += 2
                case "am", "a.m": unit += "am"; end += 1
                case "pm", "p.m": unit += "pm"; end += 1
                case "o'clock": end += 1
                default: break
                }
            }
            // "five dollars fifty" is one amount.
            if unit == "$" && !number.value.contains(".") && end < tokens.count {
                var k = end
                if tokens[k].text == "and" { k += 1 }
                if k < tokens.count, let cents = one(tokens, k), let c = Int(cents.value), c < 100 {
                    let named = cents.end < tokens.count && tokens[cents.end].text == "cents"
                    if named || (c >= 10 && tokens[end - 1].after == " ") {
                        number.value = decimal(number.value + "." + (c < 10 ? "0" : "") + cents.value)
                        end = cents.end + (named ? 1 : 0)
                    }
                }
            }
            if unit == "c", let c = Int(number.value) {
                number.value = decimal("0." + (c < 10 ? "0" : "") + number.value)
                unit = "$"
            }
            if (unit == "am" || unit == "pm") && number.value.contains(".") {
                number.value = number.value.replacingOccurrences(of: ".", with: "")
            }

            let wordRange = tokens[i].word..<(tokens[end - 1].word + 1)
            // Numbers said back to back ("three thirty", "oh four one two") are one figure.
            if joinable, var last = items.last, unit == "" || last.unit == "" || unit == last.unit,
               clock == nil, !(last.unit == "am" || last.unit == "pm") {
                last.asPrice = number.value.count == 2 && last.asPrice == nil
                    ? decimal(last.value + "." + number.value) : nil
                last.value += number.value
                last.unit = unit.isEmpty ? last.unit : unit
                last.words = last.words.lowerBound..<wordRange.upperBound
                last.soft = false
                items[items.count - 1] = last
            } else {
                items.append(NumberItem(value: number.value, unit: unit, words: wordRange, soft: number.soft))
            }
            let gap = tokens[end - 1].after
            joinable = !gap.isEmpty && gap.allSatisfy { $0 == " " || $0 == "-" }
            i = end
        }
        return items
    }

    private struct Parsed {
        var value: String
        var end: Int
        var soft = false
        var suffix = ""
    }

    private static func decimal(_ text: String) -> String {
        var t = text
        if t.contains(".") {
            while t.hasSuffix("0") { t.removeLast() }
            if t.hasSuffix(".") { t.removeLast() }
        }
        return t
    }

    private static func digits(_ text: String) -> Parsed? {
        guard text.first?.isNumber == true, text.first?.isASCII == true else { return nil }
        let body = text.prefix { ($0.isNumber && $0.isASCII) || ".,:".contains($0) }
        var suffix = String(text.dropFirst(body.count))
        var value = body.filter { $0 != "," }
        while value.last.map({ ".:".contains($0) }) == true { value.removeLast() }
        // "5'11" keeps every digit, so that none can be slipped in.
        if suffix.contains(where: \.isNumber) { return Parsed(value: text, end: 0) }
        if let colon = value.firstIndex(of: ":"), value[colon...].count == 3 {
            let hour = String(value[..<colon])
            let minutes = String(value[value.index(after: colon)...])
            value = minutes == "00" ? hour : hour + minutes
        } else if value.filter({ $0 == "." }).count == 1 {
            value = decimal(value)
        }
        switch suffix {
        case "am", "a.m": suffix = "am"
        case "pm", "p.m": suffix = "pm"
        case "k": if let n = Double(value) { value = String(Int((n * 1_000).rounded())) }; suffix = ""
        default: suffix = ""
        }
        return Parsed(value: value, end: 0, suffix: suffix)
    }

    /// "600k" and "six hundred k" are 600,000.
    private static func thousands(_ value: inout String, _ end: inout Int, _ tokens: [Token]) {
        guard end < tokens.count, tokens[end].text == "k", tokens[end - 1].after == " ",
              let number = Double(value) else { return }
        value = String(Int((number * 1_000).rounded()))
        end += 1
    }

    private static func one(_ tokens: [Token], _ start: Int) -> Parsed? {
        guard start < tokens.count else { return nil }
        let first = tokens[start].text

        if var parsed = digits(first) {
            var end = start + 1
            // "2 point 4" is the same as "2.4".
            while end + 1 < tokens.count, tokens[end].text == "point", isFigure(tokens[end + 1].text) {
                parsed.value += "." + tokens[end + 1].text
                end += 2
            }
            thousands(&parsed.value, &end, tokens)
            if end < tokens.count, let scale = scales[tokens[end].text], let value = Double(parsed.value) {
                parsed.value = String(Int((value * Double(scale)).rounded()))
                end += 1
            }
            parsed.end = end
            return parsed
        }
        // "oh" is zero only next to another number.
        if first == "oh" || first == "o" {
            let next = start + 1 < tokens.count ? tokens[start + 1].text : ""
            let previous = start > 0 ? tokens[start - 1].text : ""
            if units[next] != nil || next == "oh" || units[previous] != nil || tens[previous] != nil {
                return Parsed(value: "0", end: start + 1)
            }
            return nil
        }

        var total = 0, current = 0, i = start
        var used = false, ordinal = false
        if first == "a" && start + 1 < tokens.count
            && (tokens[start + 1].text == "hundred" || scales[tokens[start + 1].text] != nil) {
            current = 1
            i += 1
        }
        loop: while i < tokens.count && !ordinal {
            let text = tokens[i].text
            let open = current % 100 == 0
            if let v = units[text], open || (current % 10 == 0 && current % 100 >= 20 && v > 0 && v < 10) {
                if used && open && current == 0 && total == 0 { break }
                current += v
            } else if let v = tens[text], open {
                if used && current == 0 && total == 0 { break }
                current += v
            } else if let v = ordinals[text], open || (current % 10 == 0 && current % 100 >= 20 && v < 10) {
                current += v
                ordinal = true
            } else if text == "hundred", used || current > 0, current < 100 {
                current = max(current, 1) * 100
            } else if let scale = scales[text], used || current > 0 {
                total += max(current, 1) * scale
                current = 0
            } else if text == "and", used, current % 100 == 0, i + 1 < tokens.count,
                      units[tokens[i + 1].text] != nil || tens[tokens[i + 1].text] != nil {
                i += 1
                continue loop
            } else {
                break
            }
            used = true
            // Punctuation ends a spoken number.
            let gap = tokens[i].after
            i += 1
            if !gap.allSatisfy({ $0 == " " || $0 == "-" }) { break }
        }
        guard used else { return nil }
        var value = String(total + current)
        // Repeats for version numbers: "two point four point one".
        while i + 1 < tokens.count && tokens[i].text == "point" {
            var k = i + 1
            var fraction = ""
            while k < tokens.count, let v = units[tokens[k].text], v < 10 {
                fraction += String(v)
                k += 1
            }
            if fraction.isEmpty { break }
            do {
                value = value.contains(".") ? value + "." + fraction : decimal(value + "." + fraction)
                i = k
                if i < tokens.count, let scale = scales[tokens[i].text], let number = Double(value) {
                    value = String(Int((number * Double(scale)).rounded()))
                    i += 1
                }
            }
        }
        thousands(&value, &i, tokens)
        let single = i == start + 1
        return Parsed(value: value, end: i, soft: single && (first == "one" || ordinals[first] != nil))
    }
}
