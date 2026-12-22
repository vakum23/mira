import Foundation
import MiraCore
import MiraModel
import SwiftData

// astrid, Dec 21: "I should be able to reorder anything." Library's collections and lists, a
// list's lines, trackers, and the undated tasks of a day, each through the one reorder.

extension Commands {
    public func moveCollection(_ collection: LibraryCollection, in list: [LibraryCollection], before target: LibraryCollection?) -> Undo {
        reorder(list, moving: collection, before: target, order: \.sortOrder, message: "\(collection.title) · moved")
    }

    public func moveList(_ masterList: MasterList, in list: [MasterList], before target: MasterList?) -> Undo {
        reorder(list, moving: masterList, before: target, order: \.sortOrder, message: "\(masterList.title) · moved")
    }

    /// A line of a list, by its place in the list.
    public func moveLine(of masterList: MasterList, from: Int, before: Int?) -> Undo {
        reorder(masterList, \.lines, from: from, before: before, message: "\(masterList.title) · line moved")
    }

    public func moveTracker(_ tracker: Tracker, in list: [Tracker], before target: Tracker?) -> Undo {
        reorder(list, moving: tracker, before: target, order: \.sortOrder, message: "\(tracker.name.capitalizedFirst) · moved")
    }

    /// An undated task among the day's others (Today's list, a day's Any time). A repeating
    /// task keeps one place, so it moves on each of its days.
    public func moveDayTask(_ entry: Entry, in list: [Entry], before target: Entry?) -> Undo {
        reorder(list, moving: entry, before: target, order: \.sortOrder, message: "\(entry.title.withoutDoneMark) · moved")
    }
}

// Build 12: People and a collection's things, in her order.

extension Commands {
    /// Someone in People among everyone else (`Queries.everyone()`).
    public func movePerson(_ person: Person, in list: [Person], before target: Person?) -> Undo {
        reorder(list, moving: person, before: target, order: \.sortOrder, message: "\(person.name.withoutLeadingEmoji) · moved")
    }

    /// A thing in its collection, among the whole shelf (`Queries.shelf(in:)`), so a filtered
    /// view's move keeps every other thing where it was.
    public func moveItem(_ item: CollectionItem, in list: [CollectionItem], before target: CollectionItem?) -> Undo {
        reorder(list, moving: item, before: target, order: \.sortOrder, message: "\(item.title.withoutLeadingEmoji) · moved")
    }
}

extension Queries {
    /// Everyone in People in her order: where she put them, then A to Z. Until she moves someone
    /// every order is 0, so it reads A to Z as it always did; someone she adds goes last.
    public func everyone() -> [Person] {
        let all = (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        return all.sorted { a, b in
            if a.sortOrder != b.sortOrder { return a.sortOrder < b.sortOrder }
            let byName = a.name.withoutLeadingEmoji.localizedStandardCompare(b.name.withoutLeadingEmoji)
            if byName != .orderedSame { return byName == .orderedAscending }
            return a.createdAt < b.createdAt
        }
    }

    /// A collection's things as the shelf shows them: under way, finished, waiting, set aside
    /// (`CollectionItem.shelfOrder`), and inside each her order, then newest first. Never ordered,
    /// every order is 0, so it reads exactly as before; a thing she adds goes last.
    public func shelf(in collection: LibraryCollection, tag: String? = nil) -> [CollectionItem] {
        CollectionItem.shelfOrder(CollectionItem.herOrder(items(in: collection, tag: tag)))
    }
}

extension CollectionItem {
    /// Her order (a smaller `sortOrder` first), keeping the given order where two are the same.
    public static func herOrder(_ items: [CollectionItem]) -> [CollectionItem] {
        items.enumerated().sorted { ($0.element.sortOrder, $0.offset) < ($1.element.sortOrder, $1.offset) }.map(\.element)
    }

    /// Which part of the shelf it sits in, as `shelfOrder` puts them: under way, finished,
    /// waiting, set aside. A thing moves only among those in the same part.
    public var shelfPart: Int { isStarted ? 0 : isDone ? 1 : isSetAside ? 3 : 2 }
}
