import Foundation

/// Words that hint a line has a date or time in it. The on-device model is asked for the date
/// only when one of these is there and the rules found none, so most lines never wait on it.
public enum DateCues {
    static let words: Set<String> = [
        "january", "february", "march", "april", "may", "june", "july", "august", "september", "october",
        "november", "december", "jan", "feb", "mar", "apr", "jun", "jul", "aug", "sep", "sept", "oct", "nov", "dec",
        "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday",
        "mon", "tue", "tues", "wed", "thu", "thur", "thurs", "fri", "sat", "sun",
        "today", "tonight", "tomorrow", "tmrw", "tmr", "yesterday", "weekend", "weekday", "morning", "afternoon",
        "evening", "night", "noon", "midnight", "eod", "eow", "eom", "am", "pm",
        "christmas", "xmas", "thanksgiving", "easter", "halloween", "valentine", "valentines", "nye", "birthday",
        "spring", "summer", "autumn", "fall", "winter", "week", "weeks", "month", "months", "day", "days",
        "next", "later", "soon", "before", "after", "until", "till", "by", "deadline", "due",
    ]

    public static func has(_ text: String) -> Bool {
        let lower = text.lowercased()
        // A number with am/pm or a clock time: "3pm", "10:30".
        if lower.range(of: #"\b\d{1,2}(:\d{2})?\s?(am|pm|a|p)\b"#, options: .regularExpression) != nil { return true }
        if lower.range(of: #"\b\d{1,2}:\d{2}\b"#, options: .regularExpression) != nil { return true }
        // "the 3rd", "12/24", "in 3 days".
        if lower.range(of: #"\b\d{1,2}(st|nd|rd|th)\b"#, options: .regularExpression) != nil { return true }
        if lower.range(of: #"\b\d{1,2}/\d{1,2}\b"#, options: .regularExpression) != nil { return true }
        let tokens = lower.split(whereSeparator: { !$0.isLetter }).map(String.init)
        return tokens.contains { words.contains($0) }
    }
}
