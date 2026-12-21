import Foundation
import SwiftData
import MiraCore
import MiraModel

/// How a thing is set up on the last step (walkthrough step 5).
public struct ThingSetup: Sendable {
    /// The page or episode she's on now.
    public var startAt: Double?
    /// Its length, when the catalogue didn't know it.
    public var total: Double?
    public var tile: TileStyle
    public var dailyGoal: Double?
    public var finishBy: LocalDay?

    public init(startAt: Double? = nil, total: Double? = nil, tile: TileStyle = .widget,
                dailyGoal: Double? = nil, finishBy: LocalDay? = nil) {
        self.startAt = startAt; self.total = total; self.tile = tile
        self.dailyGoal = dailyGoal; self.finishBy = finishBy
    }
}

extension Queries {
    /// "One of your books?": her things of the tracker's kind that aren't finished, for picking
    /// what a tracker follows. Shows and films go together; nil or `.other` offers everything.
    public func trackable(_ only: ItemType?) -> [CollectionItem] {
        let fits: (ItemType) -> Bool = { t in
            guard let only, only != .other else { return true }
            if only == .show || only == .film { return t == .show || t == .film }
            return t == only
        }
        return collections().flatMap { items(in: $0) }.filter { !$0.isDone && fits($0.itemType) }
    }

    /// Where she's got to in a thing: where she started plus what she's logged since.
    public func reached(_ tracker: Tracker, through day: LocalDay) -> Double {
        (tracker.config.startAt ?? 0) + runningTotal(of: tracker, through: day)
    }

    /// What a thing tracker shows: the item as it is now, or the tracker's own copy once the
    /// item has left the library. Nil when it follows nothing (she removed it from both).
    public func thing(of tracker: Tracker) -> ThingCopy? {
        if let item = item(of: tracker) {
            return ThingCopy(title: item.title, creator: item.creator, coverRef: item.coverRef, type: item.itemType,
                             total: item.total ?? tracker.config.copy?.total ?? tracker.goal, reached: tracker.config.copy?.reached)
        }
        return tracker.config.copy
    }

    /// The trackers following an item, so removing it can ask about them.
    public func trackers(following item: CollectionItem) -> [Tracker] {
        trackers().filter { $0.itemID == item.id }
    }

    /// What she logged on a day before this one, for "20 pages yesterday".
    /// The logs for the thing the tracker follows now, not the ones before it.
    public func itemLogs(_ tracker: Tracker) -> [TrackerLog] {
        let since = tracker.config.itemSince
        return (tracker.logs ?? []).filter { log in log.deletedAt == nil && (since.map { log.createdAt >= $0 } ?? true) }
    }

    /// A one-tap thing (a game played, a film watched) was logged on this day.
    public func loggedThing(_ tracker: Tracker, on day: LocalDay) -> Bool {
        itemLogs(tracker).contains { $0.dayISO == day.iso }
    }

    /// Days with a log in the week of `day`, for "3 sessions this week".
    public func sessions(_ tracker: Tracker, inWeekOf day: LocalDay, weekStart: Weekday) -> Int {
        let start = day.startOfWeek(weekStart)
        let end = start.adding(days: 7)
        return Set(itemLogs(tracker).map(\.dayISO).filter { $0 >= start.iso && $0 < end.iso }).count
    }

    /// What she logged on the thing on one day, for "10 pages today".
    public func loggedAmount(_ tracker: Tracker, on day: LocalDay) -> Double {
        itemLogs(tracker).filter { $0.dayISO == day.iso }.reduce(0) { $0 + $1.value }
    }

    /// "10 pages today", "1 chapter today"; empty when nothing was logged or the thing is a yes.
    public func todayLine(_ tracker: Tracker, type: ItemType, on day: LocalDay) -> String {
        guard let unit = ThingUnit.of(type).unit else { return "" }
        let n = loggedAmount(tracker, on: day)
        guard n > 0 else { return "" }
        let count = n == n.rounded() ? String(Int(n)) : String(format: "%.1f", n)
        return "\(count) \(n == 1 ? String(unit.dropLast()) : unit) today"
    }

    public func lastDayLogged(_ tracker: Tracker, before day: LocalDay) -> (day: LocalDay, amount: Double)? {
        let logs = itemLogs(tracker).filter { $0.dayISO < day.iso }
        guard let last = logs.map(\.dayISO).max(), let d = LocalDay(iso: last) else { return nil }
        return (d, logs.filter { $0.dayISO == last }.reduce(0) { $0 + $1.value })
    }
}

extension Commands {
    /// Keeps the tracker's copy of its thing current, so it outlives the item.
    func refreshCopy(_ tracker: Tracker, through day: LocalDay) {
        let q = Queries(context)
        guard tracker.mode == .thing, let item = q.item(of: tracker) else { return }
        var c = tracker.config
        c.copy = ThingCopy(title: item.title, creator: item.creator, coverRef: item.coverRef, type: item.itemType,
                           total: item.total ?? c.copy?.total ?? tracker.goal, reached: q.reached(tracker, through: day))
        tracker.config = c
    }

    /// "Where did you stop?": she gives the page (or episode) she's on, and the difference is
    /// logged. `askToFinish` is true once, when that reaches the end.
    public func logReached(_ tracker: Tracker, page: Double, on day: LocalDay) -> (undo: Undo, askToFinish: Bool) {
        let now = Queries(context).reached(tracker, through: day)
        let amount = WhereStopped.amount(reaching: page, from: now)
        guard amount != 0 else { return (Undo("Nothing changed") {}, false) }
        let (u, ask) = logThing(tracker, amount: amount, on: day)
        let thing = Queries(context).thing(of: tracker)
        let total = thing?.total
        let unit = ThingUnit.of(thing?.type ?? tracker.config.itemType ?? .book).unit ?? "pages"
        return (Undo("Logged · " + WhereStopped.pageLine(page, total: total, unit: unit == "pages" ? "page" : String(unit.dropLast())),
                     revert: u.revert), ask)
    }

    /// "I finished it", once she's said yes to "Mark as finished?": the rest is logged to the
    /// end, and the item's start tag swaps for its finish tag.
    public func finishThing(_ tracker: Tracker, on day: LocalDay) -> Undo {
        var parts: [Undo] = []
        let q = Queries(context)
        if let total = q.thing(of: tracker)?.total {
            let left = total - q.reached(tracker, through: day)
            if left > 0 { parts.append(logThing(tracker, amount: left, on: day).undo) }
        }
        parts.append(answerFinish(tracker, finished: true))
        refreshCopy(tracker, through: day)
        try? context.save()
        return Undo.combined("Marked as finished", parts)
    }

    /// Removes an item from its collection. With `alsoTrackers` its trackers let go of it too,
    /// and ask what's next; without, they keep their own copy and carry on (walkthrough step 9).
    public func remove(_ item: CollectionItem, alsoTrackers: Bool, today: LocalDay) -> Undo {
        let trackers = Queries(context).trackers(following: item)
        for t in trackers { refreshCopy(t, through: today) }
        let before = trackers.map { ($0, $0.itemID, $0.configData) }
        if alsoTrackers {
            for t in trackers {
                var c = t.config
                c.copy = nil
                c.startAt = nil
                c.askedToFinish = nil
                t.config = c
                t.itemID = nil
            }
        }
        let gone = remove(item)
        return Undo(alsoTrackers && !trackers.isEmpty ? "Removed from both" : gone.message) { [self] in
            try gone.revert()
            for (t, id, data) in before { t.itemID = id; t.configData = data }
            try? context.save()
        }
    }

    /// A tracker that lets go of its thing starts on the next one ("What are you reading next?").
    /// Its history stays; where she is starts again from the new thing.
    public func follow(_ tracker: Tracker, _ pick: ThingPick, setup: ThingSetup = ThingSetup()) throws -> Undo {
        let beforeID = tracker.itemID, beforeConfig = tracker.configData, beforeName = tracker.name, beforeGoal = tracker.goal
        let (made, item, u) = try trackThing(pick, name: tracker.name, setup: setup)
        // trackThing made a second tracker; keep hers and take over its settings.
        tracker.itemID = item.id
        tracker.goal = made.goal
        var c = made.config
        c.startAt = (c.startAt ?? 0) - runningTotalBefore(tracker)
        c.itemSince = Date()
        tracker.config = c
        made.deletedAt = Date()
        try? context.save()
        return Undo("Now on \(item.title)") { [self] in
            try u.revert()
            tracker.itemID = beforeID
            tracker.configData = beforeConfig
            tracker.name = beforeName
            tracker.goal = beforeGoal
            try? context.save()
        }
    }

    /// Films that were filed into Shows (both come from TMDB) move to Films, made quietly if
    /// there's none, each with a "Mira did" line she can take back. Returns how many moved.
    @discardableResult
    public func refileFilms() -> Int {
        let q = Queries(context)
        var moved = 0
        for shows in q.collections() where shows.itemType == .show || shows.itemType == .anime {
            for item in q.items(in: shows) where item.itemTypeRaw == ItemType.film.rawValue {
                let films: LibraryCollection
                if let f = q.collections().first(where: { $0.itemType == .film }) {
                    films = f
                } else if let (f, _) = try? addCollection(title: "Films", source: shows.source, type: .film) {
                    films = f
                } else { continue }
                item.collection = films
                let a = record(.moved, what: "Moved “\(item.title)” to Films", why: "It's a film, not a show", target: item.id)
                a.tagsBefore = [shows.id.uuidString]
                moved += 1
            }
        }
        if moved > 0 { try? context.save() }
        return moved
    }

    /// Everything logged so far, so a new thing starts from where she says, not from the old total.
    private func runningTotalBefore(_ tracker: Tracker) -> Double {
        (tracker.logs ?? []).filter { $0.deletedAt == nil }.reduce(0) { $0 + $1.value }
    }

    /// "Nothing" to look it up from: a thing that is just its name, with no picture and nothing
    /// added to the library.
    public func trackNamed(_ name: String, setup: ThingSetup = ThingSetup()) throws -> (Tracker, Undo) {
        var c = TrackerConfig(mode: .thing)
        c.itemType = .other
        c.startAt = setup.startAt.flatMap { $0 > 0 ? $0 : nil }
        c.tile = setup.tile == .widget ? nil : setup.tile
        c.dailyGoal = setup.dailyGoal
        c.finishBy = setup.finishBy
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        c.copy = ThingCopy(title: title, type: .other, total: setup.total, reached: c.startAt)
        return try addTracker(name: title, config: c, goal: setup.total)
    }

    /// Changes a tracker's tile and goal from its tile, later (walkthrough: the goal can wait).
    public func setUp(_ tracker: Tracker, tile: TileStyle, dailyGoal: Double?, finishBy: LocalDay?) -> Undo {
        let before = tracker.configData
        var c = tracker.config
        c.tile = tile == .widget ? nil : tile
        c.dailyGoal = dailyGoal
        c.finishBy = finishBy
        tracker.config = c
        try? context.save()
        return Undo("Saved") { [self] in
            tracker.configData = before
            try? context.save()
        }
    }
}
