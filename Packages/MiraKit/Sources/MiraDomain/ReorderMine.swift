import Foundation
import MiraCore
import MiraModel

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
