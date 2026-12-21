import CoreGraphics
import Foundation

extension WordWidth {
    /// The title with any word wider than `width` cut to what fits and "…", so a chip can keep
    /// the same lines as its neighbours without SwiftUI breaking that word mid-way (UI final
    /// recheck 5: one No time chip stayed on one line while the chips beside it took two).
    public static func clipWords(_ title: String, in width: CGFloat, serif size: CGFloat) -> String {
        guard width > 0, !fits(title, in: width, serif: size) else { return title }
        return title.split(separator: " ", omittingEmptySubsequences: false).map { part -> String in
            let word = String(part)
            guard whole(word, serif: size) > width else { return word }
            var chars = Array(word)
            while chars.count > 1 && whole(String(chars) + "…", serif: size) > width { chars.removeLast() }
            return String(chars) + "…"
        }.joined(separator: " ")
    }
}
