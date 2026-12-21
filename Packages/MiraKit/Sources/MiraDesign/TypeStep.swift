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

    /// Apple's sizes for each text style at xSmall … xxxLarge, AX1 … AX5 (index 3 is Large).
    public static let sizes: [Font.TextStyle: [CGFloat]] = [
        .largeTitle: [31, 32, 33, 34, 36, 38, 40, 44, 48, 52, 56, 60],
        .title: [25, 26, 27, 28, 30, 32, 34, 38, 43, 48, 53, 58],
        .title2: [19, 20, 21, 22, 24, 26, 28, 34, 39, 44, 50, 56],
        .title3: [17, 18, 19, 20, 22, 24, 26, 31, 37, 43, 49, 55],
        .headline: [14, 15, 16, 17, 19, 21, 23, 28, 33, 40, 47, 53],
        .body: [14, 15, 16, 17, 19, 21, 23, 28, 33, 40, 47, 53],
        .callout: [13, 14, 15, 16, 18, 20, 22, 26, 32, 38, 44, 51],
        .subheadline: [12, 13, 14, 15, 17, 19, 21, 25, 30, 36, 42, 49],
        .footnote: [12, 12, 12, 13, 15, 17, 19, 23, 27, 33, 38, 44],
        .caption: [11, 11, 11, 12, 14, 16, 18, 22, 26, 32, 37, 43],
        .caption2: [11, 11, 11, 11, 13, 15, 17, 20, 24, 29, 34, 40],
    ]

    /// How much a hand-sized font grows at a text size, as `MiraTheme.Fonts` grows it. For a view
    /// that caps parts of itself at different sizes: `@ScaledMetric` reads the view's own size,
    /// not a cap set inside its body.
    public static func factor(for size: CGFloat, at type: DynamicTypeSize) -> CGFloat {
        let row = sizes[style(for: size)] ?? sizes[.body]!
        let i = DynamicTypeSize.allCases.firstIndex(of: type) ?? 3
        return row[min(i, row.count - 1)] / row[3]
    }
}

