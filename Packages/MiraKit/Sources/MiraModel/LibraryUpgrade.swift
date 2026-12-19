import Foundation
import SwiftData
import MiraCore

/// Gives version 1's trackers and collections the settings they always implied, once, after
/// the store moves to version 2. Safe to run again: it only fills what is empty.
public enum LibraryUpgrade {
    public static func fill(_ context: ModelContext) {
        // Runs inside the version 2 stage, so it reads the frozen trackers version 2 shares.
        for t in (try? context.fetch(FetchDescriptor<MiraSchemaV5.Tracker>())) ?? [] where t.configData == nil {
            let kind = TrackerKind(rawValue: t.kindRaw) ?? .custom
            let style = TrackerStyle(rawValue: t.styleRaw) ?? .count
            t.configData = BlobCoding.encode(Tracker.implied(kind: kind, style: style, targetDayISO: t.targetDayISO))
        }
        // Runs inside the version 2 stage, so it reads version 2's frozen collections.
        for c in (try? context.fetch(FetchDescriptor<MiraSchemaV2.LibraryCollection>())) ?? [] where c.sourceRaw == nil {
            let match = SourceMatcher.match(c.title) ?? SourceMatcher.byStyle(CollectionStyle(rawValue: c.styleRaw) ?? .shelf)
            c.sourceRaw = match.source.rawValue
            c.itemTypeRaw = match.type.rawValue
        }
    }
}

/// Turns statuses into tags, once, after the store moves to version 3: each collection's
/// statuses become its tags in plain words ("in progress" in Books is "Reading"), with
/// start and finish guessed from them, and each item gets its status as a tag. Safe to run
/// again: it only fills collections with no tags yet.
public enum TagUpgrade {
    /// Inside the version 3 stage: version 3's collections are the frozen ones version 5 kept.
    static func fillFrozen(_ context: ModelContext) {
        for c in (try? context.fetch(FetchDescriptor<MiraSchemaV5.LibraryCollection>())) ?? [] where c.tags.isEmpty {
            let implied = SourceMatcher.match(c.title) ?? SourceMatcher.byStyle(CollectionStyle(rawValue: c.styleRaw) ?? .shelf)
            let source = c.sourceRaw.flatMap(CollectionSource.init(rawValue:)) ?? implied.source
            let type = c.itemTypeRaw.flatMap(ItemType.init(rawValue:)) ?? (c.sourceRaw == nil ? implied.type : source.defaultType)
            let (tags, start, finish) = tagsFor(c.statuses, type: type)
            c.tags = tags
            c.startTag = start ?? c.startTag
            c.finishTag = finish ?? c.finishTag
            for item in c.items ?? [] where !item.status.isEmpty {
                let itemType = item.itemTypeRaw.flatMap(ItemType.init(rawValue:)) ?? type
                let w = CollectionTags.word(forStatus: item.status, type: itemType)
                if !item.tags.contains(w) { item.tags.insert(w, at: 0) }
            }
        }
    }

    static func tagsFor(_ statuses: [String], type: ItemType) -> (tags: [String], start: String?, finish: String?) {
        var tags: [String] = []
        for s in statuses {
            let w = CollectionTags.word(forStatus: s, type: type)
            if !w.isEmpty, !tags.contains(w) { tags.append(w) }
        }
        if tags.isEmpty { tags = CollectionTags.starter(for: type) }
        let start = statuses.count >= 3 ? CollectionTags.word(forStatus: statuses[1], type: type) : nil
        let finish = statuses.count >= 2 ? statuses.last.map { CollectionTags.word(forStatus: $0, type: type) } : nil
        return (tags, start, finish)
    }

    public static func fill(_ context: ModelContext) {
        for c in (try? context.fetch(FetchDescriptor<LibraryCollection>())) ?? [] where c.tags.isEmpty {
            let type = c.itemType
            var tags: [String] = []
            for s in c.statuses {
                let w = CollectionTags.word(forStatus: s, type: type)
                if !w.isEmpty, !tags.contains(w) { tags.append(w) }
            }
            if tags.isEmpty { tags = CollectionTags.starter(for: type) }
            c.tags = tags
            if c.statuses.count >= 3 { c.startTag = CollectionTags.word(forStatus: c.statuses[1], type: type) }
            if c.statuses.count >= 2, let last = c.statuses.last { c.finishTag = CollectionTags.word(forStatus: last, type: type) }
            for item in c.items ?? [] where !item.status.isEmpty {
                let w = CollectionTags.word(forStatus: item.status, type: item.itemType)
                if !item.tags.contains(w) { item.tags.insert(w, at: 0) }
            }
        }
    }
}
