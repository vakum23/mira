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

    /// The whole title's width on one line, remembered the same way.
    public static func whole(_ title: String, serif size: CGFloat) -> CGFloat {
        let key = Key(title: "\u{1}" + title, size: size)
        lock.lock()
        if let hit = cache[key] { lock.unlock(); return hit }
        lock.unlock()
        let font = CTFontCreateWithName("Fraunces" as CFString, size, nil)
        let s = NSAttributedString(string: title, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
        let w = CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(s), nil, nil, nil))
        lock.lock()
        if cache.count > 4000 { cache.removeAll() }
        cache[key] = w
        lock.unlock()
        return w
    }

    /// How a short title sits in a block of `height`: lines of whole words, and whether the time
    /// line still fits under it. The title comes first: a cut title loses its time line before it
    /// loses its words (UX recheck P11: a 1-hour event in a narrow week column read "Check…").
    public static func blockLines(title: String, width: CGFloat, height: CGFloat, serif size: CGFloat,
                                  wantsTime: Bool, most: Int = 3) -> (lines: Int, time: Bool) {
        let lineH = size * 1.25, timeH: CGFloat = 14, pad: CGFloat = 6
        let wordsFit = fits(title, in: width, serif: size)
        let needed = wordsFit ? max(1, Int((whole(title, serif: size) / max(1, width)).rounded(.up))) : 1
        let room = max(1, Int((height - pad) / lineH))
        let lines = min(most, needed, room)
        let time = wantsTime && CGFloat(lines) * lineH + timeH + pad <= height
        return (max(1, lines), time)
    }

    /// How many lines a title takes at `width`, breaking only between words as Text does
    /// (greedy). A word wider than the column counts one line of its own (it would be cut).
    /// Build 9: a repeating task beside an event was given two lines when it needed three.
    public static func lines(_ title: String, in width: CGFloat, serif size: CGFloat) -> Int {
        let words = title.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty, width > 0 else { return 1 }
        let space = whole("a a", serif: size) - 2 * whole("a", serif: size)
        var count = 1, used: CGFloat = 0
        for word in words {
            let w = whole(word, serif: size)
            if used == 0 { used = w; continue }
            if used + space + w <= width { used += space + w } else { count += 1; used = w }
        }
        return count
    }

    private struct Key: Hashable { let title: String; let size: CGFloat }
    nonisolated(unsafe) private static var cache: [Key: CGFloat] = [:]
    private static let lock = NSLock()
}
