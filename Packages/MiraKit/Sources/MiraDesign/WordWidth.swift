import CoreText
import Foundation

/// Whether every word of a title fits whole on a line. SwiftUI breaks a word that is wider than its
/// column ("Budge / t review"); where one is, a title keeps to one line and ends in "…" instead.
public enum WordWidth {
    /// `size` is the size after Dynamic Type (a `@ScaledMetric`).
    public static func fits(_ title: String, in width: CGFloat, serif size: CGFloat) -> Bool {
        widest(title, serif: size) <= width
    }

    /// The widest word's width, remembered: every row asks on every redraw, and making the font
    /// and measuring each time was a real share of a slow tick (UX review P5).
    public static func widest(_ title: String, serif size: CGFloat) -> CGFloat {
        let key = Key(title: title, size: size)
        lock.lock()
        if let hit = cache[key] { lock.unlock(); return hit }
        lock.unlock()
        let font = CTFontCreateWithName("Fraunces" as CFString, size, nil)
        let w = title.split(whereSeparator: \.isWhitespace).map { word -> CGFloat in
            let s = NSAttributedString(string: String(word), attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
            return CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(s), nil, nil, nil))
        }.max() ?? 0
        lock.lock()
        if cache.count > 4000 { cache.removeAll() }
        cache[key] = w
        lock.unlock()
        return w
    }

    private struct Key: Hashable { let title: String; let size: CGFloat }
    nonisolated(unsafe) private static var cache: [Key: CGFloat] = [:]
    private static let lock = NSLock()
}
