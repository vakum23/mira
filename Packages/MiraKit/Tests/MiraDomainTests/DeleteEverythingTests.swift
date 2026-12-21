#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
import MiraDesign
import MiraPreviewData

/// Settings architect 6 and 14: Delete everything clears what this device kept about her, and
/// no Undo is left pointing at deleted records.
@MainActor
@Suite(.serialized)
struct DeleteEverythingTests {
    @Test func everyMiraKeyIsGone() throws {
        let shared = PreferencesTests.fresh("delete.shared")
        let standard = PreferencesTests.fresh("delete.standard")
        for key in ["mira.preferences", "mira.nudgeSettings", "mira.nebulaImportMap", "mira.noticedHidden",
                    "mira.calendarConnectDismissed", "mira.recentSearches", "mira.calendarsKeepUnseenOn"] {
            shared.set("x", forKey: key)
        }
        standard.set(true, forKey: "MiraPlanDismissed")
        standard.set("keep", forKey: "SomeoneElse")
        let container = try MiraStoreFactory.makeContainer(.preview)
        let session = MiraSession(context: container.mainContext, defaults: shared)
        session.preferences.name = "Vee"
        let (task, _) = try session.commands.add(EntryDraft(kind: .task, title: "water the plants"))
        session.performFromAsk { c in c.file(task) }
        #expect(!session.actionLog.isEmpty && session.toasts.current != nil)

        session.deleteEverything(suites: [shared, standard])

        let left = shared.dictionaryRepresentation().keys.filter(MiraDefaults.isMira)
        #expect(left == ["mira.preferences"], "only the fresh settings, saved again")
        #expect(standard.object(forKey: "MiraPlanDismissed") == nil)
        #expect(standard.string(forKey: "SomeoneElse") == "keep", "not Mira's, not touched")
        #expect(session.preferences.name == nil && session.preferences.finishedOnboarding)
        #expect(session.preferences.askName == true, "only the name is asked again (Q20)")
        #expect(session.actionLog.isEmpty && session.toasts.current == nil)
        let n = session.queries.everythingCount()
        #expect(n.things == 0 && n.pages == 0)
    }
}
#endif
