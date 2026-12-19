#if canImport(SwiftData)
import Foundation
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
import MiraServices

/// Settings architect 1, 7 and 12: one store for her settings, read the same way by the app,
/// the widgets and the nudge planner; old settings decode field by field.
@Suite(.serialized)
struct PreferencesTests {
    static func fresh(_ name: String) -> UserDefaults {
        let d = UserDefaults(suiteName: "mira.tests.\(name)")!
        d.removePersistentDomain(forName: "mira.tests.\(name)")
        return d
    }

    /// What the session saves (`save()` with its default store) is exactly what a widget reads
    /// (`Preferences.load()` with its default store): both go to `MiraDefaults.shared`.
    @Test func whatTheAppSavesIsWhatWidgetsRead() {
        let before = MiraDefaults.shared
        defer { MiraDefaults.shared = before }
        MiraDefaults.shared = Self.fresh("shared")
        var p = Preferences()
        p.weekStart = .sunday
        p.lightTheme = "forest"
        p.save()
        let widget = Preferences.load()
        #expect(widget.weekStart == .sunday && widget.lightTheme == "forest")
        #expect(widget.widgetKey == p.widgetKey)
        #expect(NudgePreferences.weekStart() == .sunday, "the nudge planner reads the same store")
    }

    /// Settings saved before the App Group was used move over once, and never overwrite.
    @Test func oldStandardSettingsMoveOnce() throws {
        let old = Self.fresh("old"), shared = Self.fresh("group")
        var p = Preferences()
        p.name = "Vee"
        old.set(try JSONEncoder().encode(p), forKey: Preferences.key)
        MiraDefaults.moveFromStandard([Preferences.key], from: old, to: shared)
        #expect(Preferences.load(shared).name == "Vee")
        p.name = "Later"
        old.set(try JSONEncoder().encode(p), forKey: Preferences.key)
        MiraDefaults.moveFromStandard([Preferences.key], from: old, to: shared)
        #expect(Preferences.load(shared).name == "Vee", "moved once; the shared value wins")
    }

    /// An old blob with a few fields, one of the wrong type, keeps everything it can read.
    @Test func anOldBlobKeepsWhatItHas() throws {
        let json = #"{"weekStart":6,"name":"Vee","finishedOnboarding":true,"closeFrom":"late","sampleIDs":["x"]}"#
        let p = try JSONDecoder().decode(Preferences.self, from: Data(json.utf8))
        #expect(p.name == "Vee" && p.finishedOnboarding && p.weekStart == Weekday(rawValue: 6))
        #expect(p.closeFrom == 17 * 60, "a value it can't read falls back to the default")
        #expect(p.sampleIDs == nil)
        #expect(p.startRitual && p.proactivity == .gentle)
    }

    /// Architect 7: "Quiet" proactivity and awake hours are read at plan time, not copied.
    @Test func nudgesReadProactivityAndAwakeHoursLive() {
        var p = Preferences()
        p.proactivity = .quiet
        p.awakeStart = 6 * 60
        p.awakeEnd = 23 * 60
        let s = NudgePreferences.effective(.standard, p)
        #expect(s.remindersOnly == true)
        #expect(s.quietStart == p.awake.quiet.0 && s.quietEnd == p.awake.quiet.1)
        var own = NudgeSettings.standard
        own.quietStart = 20 * 60; own.quietEnd = 8 * 60; own.ownQuietHours = true
        p.proactivity = .gentle
        let t = NudgePreferences.effective(own, p)
        #expect(t.remindersOnly == false && t.quietStart == 20 * 60 && t.quietEnd == 8 * 60)
    }
}
#endif
