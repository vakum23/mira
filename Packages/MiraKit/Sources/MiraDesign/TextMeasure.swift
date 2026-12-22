import CoreText
import Foundation

/// Measures words in Mira's bundled fonts, so a row with a fixed width budget (a tab bar, a day
/// strip, a calendar column) can be checked at every width and text size without a device.
public enum TextMeasure {
    public enum Face: String, Sendable { case inter = "Inter", serif = "Fraunces", serifItalic = "Fraunces-Italic" }

    /// The width of `text` set in `face` at `size` points and `weight` (100–900).
    public static func width(_ text: String, _ face: Face, size: CGFloat, weight: Double = 400) -> CGFloat {
        let font = descriptor(face).map {
            CTFontCreateWithFontDescriptor(CTFontDescriptorCreateCopyWithAttributes(
                $0, [kCTFontVariationAttribute: [0x7767_6874: weight]] as CFDictionary), size, nil)
        } ?? CTFontCreateWithName(face.rawValue as CFString, size, nil)
        let s = NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
        return CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(s), nil, nil, nil))
    }

    /// The widest single word of `text`: what must fit for words never to break.
    public static func widestWord(_ text: String, _ face: Face, size: CGFloat, weight: Double = 400) -> CGFloat {
        text.split(whereSeparator: \.isWhitespace).map { width(String($0), face, size: size, weight: weight) }.max() ?? 0
    }

    private static func descriptor(_ face: Face) -> CTFontDescriptor? {
        guard let url = Bundle.module.url(forResource: face.rawValue, withExtension: "ttf"),
              let all = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor] else { return nil }
        return all.first
    }
}
