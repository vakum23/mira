import Foundation

/// The one UserDefaults Mira keeps its settings in: the App Group's suite when the build has
/// one (so widgets and intents read what the app saved), the standard one otherwise.
public enum MiraDefaults {
    /// The App Group from the bundle's Info.plist ("MiraAppGroup"), when it's set.
    public static var appGroup: String? {
        guard let v = Bundle.main.object(forInfoDictionaryKey: "MiraAppGroup") as? String,
              !v.isEmpty, !v.hasPrefix("$(") else { return nil }
        return v
    }

    /// Where settings live. Tests may point it at their own suite.
    nonisolated(unsafe) public static var shared: UserDefaults = appGroup.flatMap { UserDefaults(suiteName: $0) } ?? .standard

    /// Moves Mira's own keys from the standard store into the shared suite once, so settings
    /// saved before the App Group was used aren't lost. A key the suite already has is kept.
    public static func moveFromStandard(_ keys: [String], from old: UserDefaults = .standard, to new: UserDefaults = shared) {
        guard old !== new else { return }
        let flag = "mira.movedToAppGroup"
        guard !new.bool(forKey: flag) else { return }
        for key in keys where new.object(forKey: key) == nil {
            if let v = old.object(forKey: key) { new.set(v, forKey: key) }
        }
        new.set(true, forKey: flag)
    }

    /// Delete everything: every Mira key on this device goes, in the shared suite and the
    /// standard one (settings, nudge settings, dismissed cards, recent searches, the old Nebula
    /// map). All of Mira's keys start "mira." or "Mira", so one rule finds them all.
    public static func forgetDevice(_ suites: [UserDefaults]? = nil) {
        for d in suites ?? [shared, .standard] {
            for key in d.dictionaryRepresentation().keys where isMira(key) { d.removeObject(forKey: key) }
        }
    }

    public static func isMira(_ key: String) -> Bool { key.hasPrefix("mira.") || key.hasPrefix("Mira") }
}
