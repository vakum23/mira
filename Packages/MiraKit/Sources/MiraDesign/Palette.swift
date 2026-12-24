import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Mira's eight themes (four light, four dark) and six accents, from the prototype's Settings ›
/// Themes. Studio and Ink are the colours in Colors.xcassets; the others change a few tokens.
/// Every `MiraTheme` colour reads the chosen theme when it draws, so views need no change.
public enum MiraPalette {
    public struct Theme: Identifiable, Sendable {
        public let id: String
        public let name: String
        public let dark: Bool
        /// Paper, card and accent, for the swatch in Settings.
        public let swatch: [UInt32]
        let tokens: [String: UInt32]
    }

    public static let themes: [Theme] = [
        Theme(id: "studio", name: "Studio", dark: false, swatch: [0xF4F1EC, 0xFFFFFF, 0xD18A26], tokens: [:]),
        Theme(id: "linen", name: "Linen", dark: false, swatch: [0xF2F1EA, 0xFBFBF6, 0x5F8A55], tokens: [
            "paper": 0xF2F1EA, "paper2": 0xE9E8DE, "cardWarm": 0xFBFBF6, "line": 0xDFDDD1, "rule": 0xE0DED2,
            "accent": 0x5F8A55, "accent2": 0x86AE7A, "accentSoft": 0xE9F1E3, "accentInk": 0x476B3E, "chip": 0xE9E8DE, "chipInk": 0x5C6152]),
        Theme(id: "rose", name: "Rose", dark: false, swatch: [0xF6EEEB, 0xFFF9F7, 0xBE5F76], tokens: [
            "paper": 0xF6EEEB, "paper2": 0xF0E4E0, "cardWarm": 0xFFF9F7, "line": 0xEBD8D2, "rule": 0xEBDAD4,
            "accent": 0xBE5F76, "accent2": 0xDA8B9D, "accentSoft": 0xFBE8EC, "accentInk": 0x984157, "chip": 0xF2E4E0, "chipInk": 0x7A5A5E]),
        Theme(id: "harbor", name: "Harbor", dark: false, swatch: [0xEDF0F1, 0xFAFCFC, 0x3C7891], tokens: [
            "paper": 0xEDF0F1, "paper2": 0xE3E8EA, "cardWarm": 0xFAFCFC, "line": 0xD5DDE0, "rule": 0xD8DFE2,
            "accent": 0x3C7891, "accent2": 0x6CA0B6, "accentSoft": 0xE1EEF3, "accentInk": 0x2C5A6E, "chip": 0xE1E7EA, "chipInk": 0x54636A]),
        Theme(id: "ink", name: "Ink", dark: true, swatch: [0x1E1B19, 0x2A2623, 0xE9A84A], tokens: [:]),
        Theme(id: "forest", name: "Forest", dark: true, swatch: [0x161B18, 0x222924, 0x8DBE86], tokens: [
            "paper": 0x161B18, "paper2": 0x1D231F, "card": 0x222924, "cardWarm": 0x242B26, "line": 0x323B35, "rule": 0x323B35,
            "accent": 0x8DBE86, "accent2": 0xA9D3A2, "accentSoft": 0x25332A, "accentInk": 0xA9D3A2, "chip": 0x2A322C]),
        Theme(id: "plum", name: "Plum", dark: true, swatch: [0x1C171F, 0x29222D, 0xD59BC2], tokens: [
            "paper": 0x1C171F, "paper2": 0x241E28, "card": 0x29222D, "cardWarm": 0x2B242F, "line": 0x3A313F, "rule": 0x3A313F,
            "accent": 0xD59BC2, "accent2": 0xE5B6D5, "accentSoft": 0x382837, "accentInk": 0xE5B6D5, "chip": 0x322A36]),
        Theme(id: "midnight", name: "Midnight", dark: true, swatch: [0x141922, 0x202733, 0xE4B765], tokens: [
            "paper": 0x141922, "paper2": 0x1A202A, "card": 0x202733, "cardWarm": 0x222936, "line": 0x313A48, "rule": 0x313A48,
            "accent": 0xE4B765, "accent2": 0xEFCB85, "accentSoft": 0x332F20, "accentInk": 0xEFCB85, "chip": 0x28303C]),
    ]

    public static let accents: [(name: String, hex: UInt32)] = [
        ("Amber", 0xD18A26), ("Clay", 0xC0643C), ("Rose", 0xBE5F76), ("Sage", 0x5F8A55), ("Harbor", 0x3C7891), ("Iris", 0x7D63B0),
    ]

    public static func theme(_ id: String?) -> Theme? { themes.first { $0.id == id } }

    /// What is in use. Set by MiraSession from the preferences.
    nonisolated(unsafe) public static var lightID = "studio"
    nonisolated(unsafe) public static var darkID = "ink"
    nonisolated(unsafe) public static var accent: UInt32?
    nonisolated(unsafe) public static var paperTone = 0

    /// The prototype's paper tones (`PAPERS` in system.js): light paper, paper2, cardWarm; dark paper, paper2.
    public static let paperTones: [(name: String, light: [UInt32], dark: [UInt32])] = [
        ("Theme", [], []),
        ("Warm", [0xF6EFE4, 0xEFE6D8, 0xFFFBF3], [0x211C17, 0x29231D]),
        ("Neutral", [0xF2F1EF, 0xE9E8E5, 0xFCFCFB], [0x1C1C1C, 0x242424]),
        ("Cool", [0xEEF1F3, 0xE4E9EC, 0xFAFCFD], [0x171B1F, 0x1E2328]),
        ("Cream", [0xF8F3E6, 0xF1EAD8, 0xFFFCF4], [0x221E16, 0x2A251B]),
    ]

    /// How far the soft button's fill moves from the card toward white in a dark theme, and how
    /// far when the pointer is over it (build 14, 5.16).
    public static let softLift = 0.10
    public static let softHoverLift = 0.18

    /// The soft button's fill. Light themes keep the recessed paper (and the hairline under the
    /// pointer). In a dark theme paper2 is darker than the card, so a soft button on a card looked
    /// like a hole, not a button (5.16): there it is a step lighter than that theme's card.
    public static func softButton(hover: Bool, dark: Bool, theme id: String? = nil) -> UInt32 {
        if dark {
            let card = theme(id ?? darkID)?.tokens["card"] ?? 0x2A2623
            return mix(card, 0xFFFFFF, hover ? softHoverLift : softLift)
        }
        return hover ? (override("line", dark: false) ?? 0xE6DED0) : (override("paper2", dark: false) ?? 0xEEEAE3)
    }

    /// A token's colour under the chosen theme and accent, or nil to use the asset catalog's.
    static func override(_ name: String, dark: Bool) -> UInt32? {
        if name == "softButton" || name == "softButtonHover" {
            return softButton(hover: name == "softButtonHover", dark: dark)
        }
        if paperTone > 0, paperTone < paperTones.count {
            let t = paperTones[paperTone]
            let set = dark ? t.dark : t.light
            switch name {
            case "paper": if set.count > 0 { return set[0] }
            case "paper2": if set.count > 1 { return set[1] }
            case "cardWarm": if set.count > 2 { return set[2] }
            default: break
            }
        }
        if let a = accent, name.hasPrefix("accent") {
            let card: UInt32 = theme(dark ? darkID : lightID)?.tokens["card"] ?? (dark ? 0x2A2623 : 0xFFFFFF)
            switch name {
            case "accent": return a
            case "accent2": return mix(a, 0xFFFFFF, 0.3)
            case "accentSoft": return mix(a, card, 0.86)
            case "accentInk": return dark ? mix(a, 0xFFFFFF, 0.4) : mix(a, 0x000000, 0.28)
            default: break
            }
        }
        return theme(dark ? darkID : lightID)?.tokens[name]
    }

    /// `a` moved toward `b` by `t`.
    static func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
        func c(_ v: UInt32, _ s: UInt32) -> Double { Double((v >> s) & 0xFF) }
        func m(_ s: UInt32) -> UInt32 { UInt32((c(a, s) * (1 - t) + c(b, s) * t).rounded()) << s }
        return m(16) | m(8) | m(0)
    }

    public static func color(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    /// A token that follows the theme, the accent and light or dark.
    static func token(_ name: String) -> Color {
        #if os(iOS) || os(visionOS)
        return Color(UIColor { traits in
            let dark = traits.userInterfaceStyle == .dark
            if let hex = override(name, dark: dark) { return UIColor(rgb: hex) }
            return UIColor(named: name, in: .module, compatibleWith: traits) ?? .clear
        })
        #elseif os(macOS)
        return Color(NSColor(name: nil) { appearance in
            let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            if let hex = override(name, dark: dark) { return NSColor(rgb: hex) }
            return NSColor(named: name, bundle: .module) ?? .clear
        })
        #else
        return Color(name, bundle: .module)
        #endif
    }
}

#if os(iOS) || os(visionOS)
extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(red: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
    }
}
#elseif os(macOS)
extension NSColor {
    convenience init(rgb: UInt32) {
        self.init(srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
    }
}
#endif
