import SwiftUI

/// Which Dynamic Type style a hand-sized font grows with (UI review 51).
///
/// Every sized font used to grow with one style (`inter` with footnote, `serif` and `hand` with
/// body), so a 15-point label grew like a 13-point footnote and a 44-point title like body text:
/// at XXL most of a screen's small text barely moved while titles jumped. Each size now grows
/// with the system style nearest to it, as Apple's own text does.
public enum TypeStep {
    public static func style(for size: CGFloat) -> Font.TextStyle {
        switch size {
        case 30...: return .largeTitle      // 34
        case 25..<30: return .title         // 28
        case 21..<25: return .title2        // 22
        case 18.5..<21: return .title3      // 20
        case 16.5..<18.5: return .body      // 17
        case 15.5..<16.5: return .callout   // 16
        case 14..<15.5: return .subheadline // 15
        case 12.5..<14: return .footnote    // 13
        case 11.5..<12.5: return .caption   // 12
        default: return .caption2           // 11
        }
    }
}
