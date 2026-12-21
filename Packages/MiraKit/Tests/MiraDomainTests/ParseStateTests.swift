#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// UX review W18: a blank page never says "Parsed".
@MainActor
@Suite("Parse state")
struct ParseStateTests {
    let container = PreviewWorld.makeContainer()
    var commands: Commands { PreviewWorld.commands(container.mainContext) }
    let today = PreviewWorld.today

    @Test func aBlankPageIsBlankThenNewOnceWrittenOn() {
        let (page, _) = commands.newPage(on: today.adding(days: 40))
        #expect(page.parseState == .blank)
        _ = commands.appendLine("call the vet", to: page)
        #expect(page.parseState == .new)
    }
}
#endif
