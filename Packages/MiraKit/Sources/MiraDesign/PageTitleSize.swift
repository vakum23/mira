import SwiftUI

/// The size of a page's big italic title (an area's, a project's): full size on iPad and Mac, a
/// step down on a phone, and smaller again at the larger text sizes, so its longest word always
/// fits the phone's width and the title wraps whole instead of one word per line (astrid, Dec 21).
public enum PageTitleSize {
    /// The base size, before Dynamic Type scales it.
    public static func base(compact: Bool, large: Bool) -> CGFloat {
        compact ? (large ? 26 : 32) : 44
    }

    /// `large` for xxLarge and up.
    public static func isLarge(_ size: DynamicTypeSize) -> Bool { size >= .xxLarge }
}
