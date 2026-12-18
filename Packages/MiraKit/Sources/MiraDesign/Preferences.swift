import SwiftUI
import MiraCore

/// The user's settings that change how Mira looks and behaves on this device.
/// Kept in UserDefaults (the App Group's when there is one, so widgets can read them).
public struct Preferences: Codable, Equatable, Sendable {
    public enum Appearance: String, Codable, Sendable, CaseIterable { case auto, light, dark }
    public enum Handedness: String, Codable, Sendable, CaseIterable { case right, left }
    public enum Paper: String, Codable, Sendable, CaseIterable { case dot, lined, plain }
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
    public var finishedOnboarding = false
    /// The name Mira greets you by and shows on the monogram, from Sign in with Apple or Settings.
    /// Optional so older saved preferences still decode.
    public var name: String?
    /// The Apple ID user identifier from Sign in with Apple. Optional so older preferences decode.
    public var appleUserID: String?
    /// Working hours, as minutes after midnight, drawn as WORK · 9 TO 5 on the schedule.
    /// Nil until set in Settings, so nothing is drawn. Optional so older preferences decode.
    public var workStart: Int?
    public var workEnd: Int?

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
