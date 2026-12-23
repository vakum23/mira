import Foundation
import MiraCore
import MiraModel

/// The user's settings that change how Mira looks and behaves on this device.
/// Kept in UserDefaults: the App Group's suite when there is one (`MiraDefaults.shared`), so
/// widgets, intents and the nudge planner read exactly what the app saved.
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
    /// The Close out card's time before Q18 gave each ritual one time. Read only to carry an
    /// older choice over (RitualTimes.swift); use `closeAt`.
    public var closeFrom = 17 * 60
    /// The one time for each ritual, as minutes after midnight: its card on Today and its
    /// notification both use it. Nil uses the start of the awake hours, and 9 PM. Optional so
    /// older preferences decode. Read them through `startAt` and `closeAt`.
    public var startMinute: Int?
    public var closeMinute: Int?
    public var paper: Paper = .lined
    public var handedness: Handedness = .right
    public var showMarks = true
    public var proactivity: Proactivity = .gentle
    /// How much Mira speaks up, as she reads it. "Hands-on" did nothing more than Helpful, so it
    /// is hidden and anyone set to it reads as Helpful; the stored choice is left as it was
    /// (build 13, 3.3).
    public var proactivityLevel: Proactivity { proactivity == .chatty ? .gentle : proactivity }
    /// The choices Settings offers.
    public static let proactivityChoices: [Proactivity] = [.quiet, .gentle]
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
    /// After Delete everything: the welcome's name step is still to be shown, on its own (Q20).
    /// Optional so older preferences decode.
    public var askName: Bool?
    /// What the welcome's sample made, by id, so "Clear sample" takes away only those and
    /// never anything of hers. Optional so older preferences decode; nil when there's none.
    public var sampleIDs: [UUID]?
    /// What imports from Nebula made on this device, by id, so "Remove what came from Nebula"
    /// tells those from things she already had that an import only matched by name (both carry
    /// a Nebula id). Only ever added to. Optional so older preferences decode.
    public var nebulaMade: [UUID]?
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
    /// Note topics she made with "Add a topic" that no note has yet (build 13, 3.14). A topic is
    /// otherwise only a word on its notes; this keeps an empty one until a note joins it. A
    /// setting, not a stored model, so no schema change. Optional so older preferences decode.
    public var madeTopics: [String]?

    /// Changes whenever a colour choice does, so the screen redraws in the new colours.
    public var themeKey: String { "\(lightTheme ?? "studio")-\(darkTheme ?? "ink")-\(accentHex.map(String.init) ?? "")-\(paperTone ?? 0)" }

    public init() {}

    public static let key = "mira.preferences"

    /// Her settings from the shared store. Older settings saved only on this device's standard
    /// store are moved over once, so widgets see them too.
    public static func load(_ defaults: UserDefaults = MiraDefaults.shared) -> Preferences {
        MiraDefaults.moveFromStandard([key, "mira.nudgeSettings"], to: defaults)
        let saved = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Preferences.self, from: $0) }
        return (saved ?? Preferences()).carryingRitualTimes(from: NudgePreferences.saved(defaults))
    }

    public func save(_ defaults: UserDefaults = MiraDefaults.shared) {
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }

    /// What widgets draw from: when one of these changes, their timelines are made again.
    public var widgetKey: String { "\(weekStart.rawValue)-\(themeKey)-\(appearance.rawValue)-\(name ?? "")" }
}

extension Preferences {
    /// Every field is read if it's there and falls back to its default if not, so settings
    /// saved by an older build (or a field added later) never reset the rest (architect 12).
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        if let v = try? c.decodeIfPresent(Appearance.self, forKey: .appearance) { appearance = v }
        if let v = try? c.decodeIfPresent(Weekday.self, forKey: .weekStart) { weekStart = v }
        if let v = try? c.decodeIfPresent(Bool.self, forKey: .startRitual) { startRitual = v }
        if let v = try? c.decodeIfPresent(Bool.self, forKey: .closeRitual) { closeRitual = v }
        if let v = try? c.decodeIfPresent(Int.self, forKey: .closeFrom) { closeFrom = v }
        startMinute = (try? c.decodeIfPresent(Int.self, forKey: .startMinute)) ?? nil
        closeMinute = (try? c.decodeIfPresent(Int.self, forKey: .closeMinute)) ?? nil
        if let v = try? c.decodeIfPresent(Paper.self, forKey: .paper) { paper = v }
        if let v = try? c.decodeIfPresent(Handedness.self, forKey: .handedness) { handedness = v }
        if let v = try? c.decodeIfPresent(Bool.self, forKey: .showMarks) { showMarks = v }
        if let v = try? c.decodeIfPresent(Proactivity.self, forKey: .proactivity) { proactivity = v }
        if let v = try? c.decodeIfPresent(Bool.self, forKey: .askReadsNotes) { askReadsNotes = v }
        if let v = try? c.decodeIfPresent(Bool.self, forKey: .askReadsPeople) { askReadsPeople = v }
        useClaudeKey = (try? c.decodeIfPresent(Bool.self, forKey: .useClaudeKey)) ?? nil
        if let v = try? c.decodeIfPresent(Bool.self, forKey: .finishedOnboarding) { finishedOnboarding = v }
        sampleIDs = (try? c.decodeIfPresent([UUID].self, forKey: .sampleIDs)) ?? nil
        askName = (try? c.decodeIfPresent(Bool.self, forKey: .askName)) ?? nil
        nebulaMade = (try? c.decodeIfPresent([UUID].self, forKey: .nebulaMade)) ?? nil
        sampleCardClosed = (try? c.decodeIfPresent(Bool.self, forKey: .sampleCardClosed)) ?? nil
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? nil
        appleUserID = (try? c.decodeIfPresent(String.self, forKey: .appleUserID)) ?? nil
        awakeStart = (try? c.decodeIfPresent(Int.self, forKey: .awakeStart)) ?? nil
        awakeEnd = (try? c.decodeIfPresent(Int.self, forKey: .awakeEnd)) ?? nil
        lightTheme = (try? c.decodeIfPresent(String.self, forKey: .lightTheme)) ?? nil
        darkTheme = (try? c.decodeIfPresent(String.self, forKey: .darkTheme)) ?? nil
        accentHex = (try? c.decodeIfPresent(UInt32.self, forKey: .accentHex)) ?? nil
        paperTone = (try? c.decodeIfPresent(Int.self, forKey: .paperTone)) ?? nil
        pageFlow = (try? c.decodeIfPresent(String.self, forKey: .pageFlow)) ?? nil
        typedFont = (try? c.decodeIfPresent(String.self, forKey: .typedFont)) ?? nil
        resetDay = (try? c.decodeIfPresent(Weekday.self, forKey: .resetDay)) ?? nil
        resetOn = (try? c.decodeIfPresent(Bool.self, forKey: .resetOn)) ?? nil
        resetDoneWeek = (try? c.decodeIfPresent(String.self, forKey: .resetDoneWeek)) ?? nil
        resetDismissedWeek = (try? c.decodeIfPresent(String.self, forKey: .resetDismissedWeek)) ?? nil
        madeTopics = (try? c.decodeIfPresent([String].self, forKey: .madeTopics)) ?? nil
    }
}
