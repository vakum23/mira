import CoreText
import Foundation

/// Whether every word of a title fits whole on a line. SwiftUI breaks a word that is wider than its
/// column ("Budge / t review"); where one is, a title keeps to one line and ends in "…" instead.
public enum WordWidth {
    /// `size` is the size after Dynamic Type (a `@ScaledMetric`).
    public static func fits(_ title: String, in width: CGFloat, serif size: CGFloat) -> Bool {
        let font = CTFontCreateWithName("Fraunces" as CFString, size, nil)
        return title.split(whereSeparator: \.isWhitespace).allSatisfy { word in
            let s = NSAttributedString(string: String(word), attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
            return CTLineGetTypographicBounds(CTLineCreateWithAttributedString(s), nil, nil, nil) <= width
        }
    }
}
