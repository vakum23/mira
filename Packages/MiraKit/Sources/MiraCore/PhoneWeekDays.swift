import Foundation
import CoreGraphics

/// How many days of hours Week › Blocks shows on a phone: three, or two when a short word
/// ("planner") wouldn't fit whole in a third of the page (UI review 48: at 320 points from xLarge
/// up a column held 49 points and the word needed 53).
public enum PhoneWeekDays {
    /// A No time chip's room in one of `days` columns of a page `page` points wide: the card's
    /// padding and the hours' gutter off the page, then the column and chip insets.
    public static func column(page: CGFloat, days: Int) -> CGFloat {
        (page - 40 - 40) / CGFloat(max(1, days)) - 6 - 14
    }

    public static func days(page: CGFloat, word: CGFloat) -> Int {
        days(page: page, gutter: 40, need: word + 20, most: 3, least: 2)
    }

    /// The most days, from `most` down to `least`, whose columns each hold `need` points: on an
    /// iPad or a narrow window a week of seven cut its chips to a few letters (UX final recheck,
    /// still open 4), so the week shows fewer days with the strip to pick from.
    public static func days(page: CGFloat, gutter: CGFloat, need: CGFloat, most: Int, least: Int) -> Int {
        let room = page - 40 - gutter
        for n in stride(from: most, through: max(1, least), by: -1) where room / CGFloat(n) >= need { return n }
        return max(1, least)
    }

    /// The first word with a letter in it ("🔁 re-schedule" → "re-schedule"): what a chip must
    /// show whole before anything else.
    public static func firstWord(_ title: String) -> String {
        let words = title.split(whereSeparator: \.isWhitespace).map(String.init)
        return words.first { $0.contains { $0.isLetter } } ?? words.first ?? ""
    }

    /// The body style's sizes from xSmall to xLarge, where Calendar's grid stops growing.
    private static let body: [CGFloat] = [14, 15, 16, 17, 19, 21, 23]
    /// A size as Dynamic Type draws it at `step` (0 = xSmall, 3 = Large), capped at xLarge.
    public static func scaled(_ size: CGFloat, step: Int) -> CGFloat {
        size * body[min(max(0, step), 4)] / body[3]
    }
}
