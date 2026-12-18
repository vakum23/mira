import Foundation
import SwiftData
import MiraCore

/// Gives version 1's trackers and collections the settings they always implied, once, after
/// the store moves to version 2. Safe to run again: it only fills what is empty.
public enum LibraryUpgrade {
    public static func fill(_ context: ModelContext) {
        for t in (try? context.fetch(FetchDescriptor<Tracker>())) ?? [] where t.configData == nil {
            t.config = Tracker.implied(kind: t.kind, style: t.style, targetDayISO: t.targetDayISO)
        }
        for c in (try? context.fetch(FetchDescriptor<LibraryCollection>())) ?? [] where c.sourceRaw == nil {
            let match = SourceMatcher.match(c.title) ?? SourceMatcher.byStyle(c.style)
            c.sourceRaw = match.source.rawValue
            c.itemTypeRaw = match.type.rawValue
        }
    }
}
