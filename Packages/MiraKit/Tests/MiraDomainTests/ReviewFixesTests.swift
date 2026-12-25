import Testing

import Foundation

/// Build 14 review: a toast says what its button said ("Delete line" → "Line deleted").
@Suite("Toasts match their actions")
struct ToastWordsTests {
    static let domain = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("Sources/MiraDomain")
    @Test func deletedNotRemoved() throws {
        let lists = try String(contentsOf: Self.domain.appendingPathComponent("Lists.swift"), encoding: .utf8)
        #expect(lists.contains("Undo(\"Line deleted\")"))
        #expect(!lists.contains("Line removed"))
        let commands = try String(contentsOf: Self.domain.appendingPathComponent("Commands.swift"), encoding: .utf8)
        #expect(!commands.contains("Removed from this day"))
    }
}

/// Build 14 reviewer's findings, held in the source where a screen can't be unit-tested here.
@Suite("Build 14 review fixes stay")
struct ReviewFixesGuardTests {
    static let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("Sources")
    static func src(_ p: String) throws -> String { try String(contentsOf: sources.appendingPathComponent(p), encoding: .utf8) }
    static let app = sources.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// B (5.53): nudges not yet asked show the off card, whose Turn on asks; no second button.
    @Test func planMyDayFitsAtTheLargestText() throws {
        let card = try Self.src("MiraFeatures/Today/PlanMyDayCard.swift")
        #expect(card.contains("FlowLayout(spacing: 10) {\n                // Says what a tap does"))
        #expect(!card.contains(".background(MiraTheme.paper2, in: Capsule())\n                .fixedSize()\n"))
    }

    @Test func nudgesAskFromTheOffCard() throws {
        let s = try Self.src("MiraFeatures/Settings/SettingsView.swift")
        #expect(s.contains("case .notAsked: NotificationsOffCard(ask: askForNudges)"))
        #expect(!s.contains("\"Allow nudges\""))
    }

    /// C: a project's kicker dot is its area's colour, not the accent.
    @Test func projectKickerUsesTheAreaColour() throws {
        #expect(try Self.src("MiraFeatures/Vision/VisionView.swift").contains("AreaTone.color(area, session.queries.areaTones())"))
    }

    /// D: lists show the list icon.
    @Test func listsUseTheListIcon() throws {
        #expect(try Self.src("MiraDesign/LineIcon.swift").contains("case list"))
        #expect(try Self.src("MiraFeatures/Library/ListsInCollections.swift").contains("LineIcon(.list"))
    }

    /// E: a switch row never picks its layout off the main thread.
    @Test func switchRowHasNoViewThatFits() throws {
        let s = try Self.src("MiraFeatures/Settings/SettingsView.swift")
        let row = s.components(separatedBy: "struct SwitchRow").dropFirst().first ?? ""
        let body = row.components(separatedBy: "\nstruct ").first ?? row
        #expect(!body.isEmpty && !body.contains("ViewThatFits"))
    }

    /// F, AB: a habit's read-only day circle is a full 44 points tall, everywhere it's drawn.
    @Test func readOnlyHabitCirclesAreFullHeight() throws {
        #expect(try Self.src("MiraDesign/HabitCheck.swift").contains(".frame(minHeight: HitSize.full)"))
    }

    /// G: margin notes are capped, and Calendar's arrows drop their words when they don't fit.
    @Test func marginNotesCappedAndArrowsFit() throws {
        #expect(try Self.src("MiraFeatures/Today/StationerySchedule.swift").contains(".dynamicTypeSize(...Self.hourCap)"))
        #expect(try Self.src("MiraFeatures/Calendar/CalendarKit.swift").contains("words: false"))
    }

    /// H: the iPad's Page | Day switch lights only on the page and on Today.
    @Test func padSwitchLightsOnlyWhereItIs() throws {
        let s = try Self.src("MiraFeatures/Root/RootView.swift")
        #expect(s.contains("case .notebook: true"))
        #expect(s.contains("case .today: false"))
        #expect(s.contains("default: nil"))
        #expect(s.contains("TodaySwitch.lit(place)"))
    }

    /// I: the launch screen is Mira's paper, light and dark, never white.
    @Test func launchScreenIsPaper() throws {
        let yml = try String(contentsOf: Self.app.appendingPathComponent("project.yml"), encoding: .utf8)
        #expect(yml.contains("UIColorName: LaunchPaper"))
        let color = try String(contentsOf: Self.app.appendingPathComponent("App/Icons/AppIcon.xcassets/LaunchPaper.colorset/Contents.json"), encoding: .utf8)
        #expect(color.contains("\"dark\""))
    }

    /// K: deleting a line keeps the open empty line under its own line; a tap away closes it.
    @Test func openLineFollowsItsLine() throws {
        let s = try Self.src("MiraFeatures/Library/ListsInCollections.swift")
        #expect(s.contains("opened = ListSlot.opened(opened, removedAt: index)"))
        #expect(s.contains(".onTapGesture { focus = nil }"))
    }

    /// M: New list and New collection are equal choices, Cancel apart.
    @Test func newOnCollectionsIsTwoEqualChoices() throws {
        #expect(try Self.src("MiraFeatures/Library/LibraryView.swift").contains("equalChoices: true"))
    }

    /// N: Plan my day's boxes sit level with their words' first line.
    @Test func planBoxesLevelWithWords() throws {
        let s = try Self.src("MiraFeatures/Today/PlanMyDayCard.swift")
        #expect(s.contains("HStack(alignment: .top, spacing: 10)"))
        #expect(s.contains(".frame(height: Self.firstLine)"))
    }

    /// P: the date button's words are never cut ("…" in Move to).
    @Test func dateButtonShowsWhole() throws {
        let s = try Self.src("MiraDesign/Pickers.swift")
        #expect(s.contains("DayPicker.noDayWords)"))
        #expect(!s.contains("DayPicker.noDayWords)\n                    .font(MiraTheme.Fonts.inter(13.5).weight(.medium))\n                    .foregroundStyle(day == nil ? MiraTheme.faint : MiraTheme.ink)\n                    .lineLimit(1)"))
        #expect(s.contains("public static let noDayWords = \"Pick a date\""))
    }

    /// T, U: pressing the open tab starts it afresh; only a real on-screen keyboard hides the tabs.
    @Test func tabsRestartAndStayForHardwareKeyboards() throws {
        let s = try Self.src("MiraFeatures/Root/RootView.swift")
        #expect(s.contains("screen.id(freshTab)"))
        #expect(s.contains("KeyboardRoom.takesRoom("))
    }
}
