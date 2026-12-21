import Foundation
import SwiftData
import MiraCore
import MiraModel

extension Queries {
    /// The tag that finishing this item puts on it; nil when its collection has none or it's
    /// already finished, so there is nothing to offer.
    public func finishTag(for item: CollectionItem) -> String? {
        guard !item.isDone, let tag = item.collection?.finishTag, !tag.isEmpty else { return nil }
        return tag
    }
}

extension Commands {
    /// Finishes an item from its Library sheet, once she's said yes to "Mark as finished?". A
    /// tracker following it finishes the same way as from Today, so the two agree. Nil when
    /// there's nothing to finish.
    public func finish(_ item: CollectionItem, on day: LocalDay) -> Undo? {
        let q = Queries(context)
        guard q.finishTag(for: item) != nil else { return nil }
        var parts = q.trackers(following: item).map { finishThing($0, on: day) }
        if let done = ThingRules.tagsOnFinish(item.tags, start: item.collection?.startTag, finish: item.collection?.finishTag) {
            parts.append(setTags(item, done))
        }
        return Undo.combined("Marked as finished", parts)
    }
}
