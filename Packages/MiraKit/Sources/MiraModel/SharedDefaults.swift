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

/// Today's readings Mira reads but never stores (Apple Health, calendar counts), kept by the app
/// in the shared settings so the widgets and the Watch show the same number as Today's tile.
/// One day only: yesterday's readings are never shown as today's.
public enum TrackerReadings {
    static let key = "mira.trackerReadings"

    /// Keeps today's readings, by tracker id. Returns whether anything changed, so the caller
    /// reloads the widgets only then.
    @discardableResult
    public static func save(_ values: [UUID: Double], day: String, _ defaults: UserDefaults = MiraDefaults.shared) -> Bool {
        var kept = load(day: day, defaults)
        let before = kept
        for (id, v) in values { kept[id] = v }
        guard kept != before || (defaults.dictionary(forKey: key)?["day"] as? String) != day else { return false }
        let plain = Dictionary(uniqueKeysWithValues: kept.map { ($0.key.uuidString, $0.value) })
        defaults.set(["day": day, "values": plain], forKey: key)
        return true
    }

    /// Today's readings, or none when they were written on another day.
    public static func load(day: String, _ defaults: UserDefaults = MiraDefaults.shared) -> [UUID: Double] {
        guard let saved = defaults.dictionary(forKey: key), saved["day"] as? String == day,
              let values = saved["values"] as? [String: Double] else { return [:] }
        return Dictionary(uniqueKeysWithValues: values.compactMap { k, v in UUID(uuidString: k).map { ($0, v) } })
    }
}

/// Today's sky as Today's chip shows it ("57°", "Clear and bright"), kept by the app for the
/// Today widget's date line. One day only; with none, the widget shows no weather at all.
public enum SkyShare {
    static let key = "mira.sky"

    public static func save(day: String, temperature: Int?, summary: String?, _ defaults: UserDefaults = MiraDefaults.shared) {
        var v: [String: Any] = ["day": day]
        if let temperature { v["temperature"] = temperature }
        if let summary { v["summary"] = summary }
        defaults.set(v, forKey: key)
    }

    /// "57° · Clear and bright", or nil when the app hasn't read today's sky.
    public static func line(day: String, _ defaults: UserDefaults = MiraDefaults.shared) -> String? {
        guard let v = defaults.dictionary(forKey: key), v["day"] as? String == day else { return nil }
        let parts = [(v["temperature"] as? Int).map { "\($0)°" }, v["summary"] as? String].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
