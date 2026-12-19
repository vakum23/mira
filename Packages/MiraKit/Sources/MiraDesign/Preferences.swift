import SwiftUI
import MiraCore

/// The user's settings that change how Mira looks and behaves on this device.
/// Kept in UserDefaults (the App Group's when there is one, so widgets can read them).
public struct Preferences: Codable, Equatable, Sendable {
    public enum Appearance: String, Codable, Sendable, CaseIterable { case auto, light, dark }
    public enum Handedness: String, Codable, Sendable, CaseIterable { case right, left }
    public enum Paper: String, Codable, Sendable, CaseIterable {
        case lined, dot, grid, plain

        /// The page's own word for it ("dotted", "blank", …).
        public var pageID: String {
            switch self {
            case .dot: "dotted"
            case .lined: "lined"
            case .grid: "grid"
            case .plain: "blank"
            }
        }

        public init(pageID: String) {
            switch pageID {
            case "dot", "dotted": self = .dot
            case "grid": self = .grid
            case "blank", "plain": self = .plain
            default: self = .lined
            }
        }
    }
    public enum Proactivity: String, Codable, Sendable, CaseIterable { case quiet, gentle, chatty }

    public var appearance: Appearance = .auto
    public var weekStart: Weekday = .monday
    public var startRitual = true
    public var closeRitual = true
    /// When the close-out card replaces the start card, as minutes after midnight.
    public var closeFrom = 17 * 60
    public var paper: Paper = .lined
    public var handedness: Handedness = .right
    public var showMarks = true
    public var proactivity: Proactivity = .gentle
    /// Ask Mira may read these. Off means the model never sees them.
    public var askReadsNotes = true
    public var askReadsPeople = true
    /// Settings › AI: Ask, parsing and Plan my day use her own Claude key. Off by default;
    /// optional so older preferences decode.
    public var useClaudeKey: Bool?
    public var claudeKeyOn: Bool {
        get { useClaudeKey ?? false }
        set { useClaudeKey = newValue ? true : nil }
    }
    public var finishedOnboarding = false
    /// What the welcome's sample made, by id, so "Clear sample" takes away only those and
    /// never anything of hers. Optional so older preferences decode; nil when there's none.
    public var sampleIDs: [UUID]?
    /// She closed the sample card on Today without clearing. Optional so older preferences decode.
    public var sampleCardClosed: Bool?
    /// The name Mira greets you by and shows on the monogram, from Sign in with Apple or Settings.
    /// Optional so older saved preferences still decode.
    public var name: String?
    /// The Apple ID user identifier from Sign in with Apple. Optional so older preferences decode.
    public var appleUserID: String?
    /// When you're usually awake, as minutes after midnight; end before start runs past midnight.
    /// Free time, the schedule and nudges follow it. Nil uses 7 AM to 11 PM. Optional so older
    /// preferences decode. (This replaced work hours: Mira doesn't assume anyone works 9 to 5.)
    public var awakeStart: Int?
    public var awakeEnd: Int?
    /// The awake hours, with the default filled in.
    public var awake: AwakeHours {
        AwakeHours(start: awakeStart ?? AwakeHours.standard.start, end: awakeEnd ?? AwakeHours.standard.end)
    }
    /// The light and dark themes and an accent over them (Settings › Themes). Nil is Studio, Ink
    /// and the theme's own accent. Optional so older preferences decode.
    public var lightTheme: String?
    public var darkTheme: String?
    public var accentHex: UInt32?
    /// Settings › Themes › Make it yours › Paper: 0 is the theme's own, then Warm, Neutral, Cool, Cream.
    public var paperTone: Int?
    /// Settings choices from the prototype that only change how Mira behaves on this device.
    /// Optional so older preferences decode; nil is the prototype's default.
    public var pageFlow: String?
    /// The Notebook text tool's font: "sans" (Inter, the default), "serif" or "hand".
    public var typedFont: String?
    /// The weekly reset: its day (nil is Sunday), whether it's on (nil is on), and which week
    /// (by its first day) it was done or dismissed for. Optional so older preferences decode.
    public var resetDay: Weekday?
    public var resetOn: Bool?
    public var resetDoneWeek: String?
    public var resetDismissedWeek: String?

    /// Changes whenever a colour choice does, so the screen redraws in the new colours.
    public var themeKey: String { "\(lightTheme ?? "studio")-\(darkTheme ?? "ink")-\(accentHex.map(String.init) ?? "")-\(paperTone ?? 0)" }

    /// Points the shared palette at these choices.
    public func applyPalette() {
        MiraPalette.lightID = lightTheme ?? "studio"
        MiraPalette.darkID = darkTheme ?? "ink"
        MiraPalette.accent = accentHex
        MiraPalette.paperTone = paperTone ?? 0
    }

    public init() {}

    static let key = "mira.preferences"

    public static func load(_ defaults: UserDefaults = .standard) -> Preferences {
        guard let data = defaults.data(forKey: key), let p = try? JSONDecoder().decode(Preferences.self, from: data) else {
            return Preferences()
        }
        return p
    }

    public func save(_ defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }

    public var colorScheme: ColorScheme? {
        switch appearance {
        case .auto: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
