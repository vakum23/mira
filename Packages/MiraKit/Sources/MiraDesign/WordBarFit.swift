import CoreText
import Foundation

/// The word bar's type size (UI review 46). The bar is one row of five words that can't wrap or
/// scroll, so its words follow Dynamic Type only as far as they still fit the width with a clear
/// gap between them and the Mira orb. Past that they stop growing; on the smallest iPhone at
/// large text they step down instead of running into each other.
public enum WordBarFit {
    /// The smallest gap between two places, in points, besides each word's own 3-point inset on
    /// both sides: at least 11 points of paper between two words.
    public static let minimumGap: CGFloat = 5
    /// Build 10: every place in the bar takes a tap this tall, across its whole share of the width.
    public static let tapHeight: CGFloat = 48
    /// Mira's orb when it stands alone for its place (iPhone).
    public static let orb: CGFloat = 26
    /// On iPhone (the bar that isn't centred) Mira's place is its orb alone, with no word.
    public static func orbOnly(place isMira: Bool, centred: Bool) -> Bool { isMira && !centred }
    /// Never smaller than this, whatever the width.
    public static let floor: CGFloat = 12

    /// The largest size up to `wanted` at which `words` fit across `width`.
    /// - Parameters:
    ///   - width: the bar's inner width (after its side insets).
    ///   - extra: room every word takes besides its letters (its highlighter inset), in points.
    ///   - fixed: room taken once besides the words (the orb and its spacing), in points.
    ///   - gap: the least room between two places.
    public static func size(words: [String], width: CGFloat, wanted: CGFloat,
                            extra: CGFloat = 6, fixed: CGFloat = 20, gap: CGFloat = minimumGap) -> CGFloat {
        guard width > 0, !words.isEmpty else { return wanted }
        var size = (wanted * 2).rounded(.down) / 2
        while size > floor {
            if needed(words: words, size: size, extra: extra, fixed: fixed, gap: gap) <= width { return size }
            size -= 0.5
        }
        return floor
    }

    /// The largest size up to `wanted` at which every word fits its own equal share of the bar,
    /// so the longest ("Calendar") never shrinks alone while the rest stay (build 14, 5.60).
    /// - Parameters:
    ///   - share: one place's width (the bar's inner width over the number of places).
    ///   - extra: room every word takes besides its letters, in points.
    public static func shareSize(words: [String], share: CGFloat, wanted: CGFloat, extra: CGFloat = 6) -> CGFloat {
        guard share > 0, !words.isEmpty else { return wanted }
        var size = (wanted * 2).rounded(.down) / 2
        while size > floor {
            if words.allSatisfy({ width(of: $0, size: size) + extra <= share }) { return size }
            size -= 0.5
        }
        return floor
    }

    /// The width the words take at `size`, set as the selected word is (the widest weight).
    public static func needed(words: [String], size: CGFloat, extra: CGFloat = 6, fixed: CGFloat = 20,
                              gap: CGFloat = minimumGap) -> CGFloat {
        let letters = words.reduce(CGFloat(0)) { $0 + width(of: $1, size: size) }
        return letters + CGFloat(words.count) * extra + fixed + CGFloat(max(words.count - 1, 0)) * gap
    }

    /// One word's width in the bar's italic serif at its semibold weight.
    public static func width(of word: String, size: CGFloat) -> CGFloat {
        let font = descriptor.map { CTFontCreateWithFontDescriptor($0, size, nil) }
            ?? CTFontCreateWithName("Fraunces" as CFString, size, nil)
        let s = NSAttributedString(string: word, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
        return CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(s), nil, nil, nil))
    }

    /// Fraunces Italic at weight 600, read straight from the bundled file.
    nonisolated(unsafe) private static let descriptor: CTFontDescriptor? = {
        guard let url = Bundle.module.url(forResource: "Fraunces-Italic", withExtension: "ttf"),
              let all = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let first = all.first else { return nil }
        let weight = 0x7767_6874 // 'wght'
        return CTFontDescriptorCreateCopyWithAttributes(first, [kCTFontVariationAttribute: [weight: 600]] as CFDictionary)
    }()
}
