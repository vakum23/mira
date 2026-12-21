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
        column(page: page, days: 3) >= word ? 3 : 2
    }

    /// The body style's sizes from xSmall to xLarge, where Calendar's grid stops growing.
    private static let body: [CGFloat] = [14, 15, 16, 17, 19, 21, 23]
    /// A size as Dynamic Type draws it at `step` (0 = xSmall, 3 = Large), capped at xLarge.
    public static func scaled(_ size: CGFloat, step: Int) -> CGFloat {
        size * body[min(max(0, step), 4)] / body[3]
    }
}
