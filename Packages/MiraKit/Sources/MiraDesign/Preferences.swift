import SwiftUI
import MiraCore
import MiraDomain

/// How her settings look on screen. The settings themselves are in MiraDomain, so the nudge
/// planner and the widgets read the same ones.
extension Preferences {
    /// Points the shared palette at these choices.
    public func applyPalette() {
        MiraPalette.lightID = lightTheme ?? "studio"
        MiraPalette.darkID = darkTheme ?? "ink"
        MiraPalette.accent = accentHex
        MiraPalette.paperTone = paperTone ?? 0
    }

    public var colorScheme: ColorScheme? {
        switch appearance {
        case .auto: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
