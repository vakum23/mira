#if canImport(SwiftData)
import Foundation
import Testing
import MiraDomain
@testable import MiraFeatures

/// Build 13, 3.1: the Inbox is one list. No "Unsorted" tab or card; older lines sit under a heading.
@MainActor
@Suite("3.1 Inbox in one list")
struct InboxOneListTests {
    @Test func noUnsortedTab() throws {
        let src = try build13Source("Sources/MiraFeatures/Inbox/InboxView.swift")
        #expect(!src.contains("(.unsorted, \"Unsorted\")"))
        #expect(!src.contains("struct UnsortedCard"))
        #expect(!src.contains("File these"))
        #expect(src.contains("Self.olderHeading()"), "the heading is drawn in the list")
        #expect(src.contains("waitingList(waiting, older: older)") && src.contains("waitingStack(waiting, older: older)"))
    }

    @Test func badgeReadsTheOneCount() throws {
        let root = try build13Source("Sources/MiraFeatures/Root/RootView.swift")
        #expect(root.contains("session.queries.waitingCount(today: session.today)"), "the badge asks the query each time")
    }
}

/// Build 13, 3.2–3.5: Trash has its own row; Hands-on is hidden; Time zone folds into Planner;
/// "What Mira did" opens the list.
@MainActor
@Suite("3.2–3.5 Settings")
struct SettingsBuild13Tests {
    typealias Page = SettingsView.SettingsPage

    @Test func trashHasItsOwnRowWithACount() throws {
        #expect(Page.groups.flatMap { $0 }.contains(.trash))
        #expect(Page.trash.title == "Trash" && Page.trash.icon == .trash)
        #expect(SettingsView.trashSummary(0) == "Empty")
        #expect(SettingsView.trashSummary(1) == "1 thing")
        #expect(SettingsView.trashSummary(12) == "12 things")
        let src = try build13Source("Sources/MiraFeatures/Settings/SettingsView.swift")
        #expect(src.contains("Self.trashSummary(session.queries.trashRowCount())"), "counted by a query")
        #expect(src.contains("case .trash: TrashSettings()"))
    }

    @Test func deleteMessagesSayItGoesToTrash() throws {
        #expect(DeleteWords.goesToTrash == "It goes to Trash.")
        #expect(DeleteWords.project(tasks: 2).hasPrefix(DeleteWords.goesToTrash))
        #expect(DeleteWords.area(projects: 0).hasPrefix(DeleteWords.goesToTrash))
        #expect(DeleteWords.area(projects: 3).hasPrefix(DeleteWords.goesToTrash))
        for (file, n) in [("Sources/MiraFeatures/Library/CollectionsAndPeople.swift", 3), ("Sources/MiraFeatures/Library/LibraryView.swift", 1),
                          ("Sources/MiraFeatures/Vision/VisionView.swift", 1), ("Sources/MiraFeatures/Vision/HabitsAndAnytime.swift", 2),
                          ("Sources/MiraDesign/ItemEditor.swift", 1), ("Sources/MiraFeatures/Calendar/EventForm.swift", 1)] {
            let src = try build13Source(file)
            #expect(src.components(separatedBy: "DeleteWords.goesToTrash").count - 1 >= n, "\(file)")
        }
        // The collection item's Remove says so too.
        let lib = try build13Source("Sources/MiraFeatures/Library/CollectionsAndPeople.swift")
        #expect(lib.contains("message: \"\\(DeleteWords.goesToTrash) It leaves"))
    }

    @Test func handsOnIsHiddenAndReadsAsHelpful() {
        var p = Preferences()
        p.proactivity = .chatty
        #expect(p.proactivityLevel == .gentle)
        #expect(p.proactivity == .chatty, "her stored setting is not rewritten")
        #expect(!Preferences.proactivityChoices.contains(.chatty))
        #expect(Preferences.Proactivity.chatty.word == "Helpful")
        p.proactivity = .quiet
        #expect(p.proactivityLevel == .quiet)
    }

    @Test func timeZoneFoldsIntoPlanner() {
        #expect(!Page.allCases.map(\.title).contains("Time zone & travel"))
        #expect(Page(rawValue: "time") == nil)
        #expect(RitualSettings.timeZoneLine("Pacific Time") == "Pacific Time, set by your device. Times stay as you wrote them, wherever you are.")
    }

    @Test func whatMiraDidOpensTheList() throws {
        let settings = try build13Source("Sources/MiraFeatures/Settings/SettingsView.swift")
        #expect(settings.contains("Button(\"What Mira did\") { session.pendingAskLog = true; openPlace(.ask) }"))
        let ask = try build13Source("Sources/MiraFeatures/Ask/AskView.swift")
        #expect(ask.contains("if session.pendingAskLog {") && ask.contains("tab = .log"))
    }
}
#endif
