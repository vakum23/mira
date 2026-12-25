#if canImport(SwiftData)
import Testing
@testable import MiraFeatures

/// Build 14, 5.53 and 5.55: Settings words.
@MainActor
struct SettingsBuild14Tests {
    @Test func notificationsOffIsSaidPlainly() {
        #expect(NotificationsOffCard.words == "Notifications are off for Mira")
    }

    @Test func whereMiraThinksIsASentenceEitherWay() {
        for on in [true, false] {
            let w = AskSettings.whereWords(keyOn: on)
            #expect(w.hasPrefix("Mira thinks "))
            #expect(w.hasSuffix("."))
        }
        #expect(AskSettings.whereWords(keyOn: false).contains("on this device"))
        #expect(AskSettings.whereWords(keyOn: true).contains("Claude key"))
    }
}
#endif

