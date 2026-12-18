import Foundation
import SwiftData
import MiraCore

/// A living widget: mood, water, steps, sleep, reading, a countdown or a custom tracker.
/// Trackers that read Apple Health store no logs; they read HealthKit when they draw.
@Model
public final class Tracker {
    public var id: UUID = UUID()
    public var kindRaw: String = TrackerKind.custom.rawValue
    public var name: String = ""
    public var unit: String?
    public var goal: Double?
    public var styleRaw: String = TrackerStyle.count.rawValue
    public var placementRaw: String = TrackerPlacement.today.rawValue
    public var readsHealth: Bool = false
    /// For countdowns.
    public var targetDayISO: String?
    /// For reading and watching trackers: the collection item it follows.
    public var itemID: UUID?
    public var sortOrder: Double = 0
    public var deletedAt: Date?

    @Relationship(deleteRule: .cascade, inverse: \TrackerLog.tracker)
    public var logs: [TrackerLog]? = []

    public init(kind: TrackerKind, name: String, style: TrackerStyle, unit: String? = nil, goal: Double? = nil) {
        self.kindRaw = kind.rawValue
        self.name = name
        self.styleRaw = style.rawValue
        self.unit = unit
        self.goal = goal
    }
}

extension Tracker {
    public var kind: TrackerKind {
        get { TrackerKind(rawValue: kindRaw) ?? .custom }
        set { kindRaw = newValue.rawValue }
    }

    public var style: TrackerStyle {
        get { TrackerStyle(rawValue: styleRaw) ?? .count }
        set { styleRaw = newValue.rawValue }
    }

    public var placement: TrackerPlacement {
        get { TrackerPlacement(rawValue: placementRaw) ?? .today }
        set { placementRaw = newValue.rawValue }
    }

    public var targetDay: LocalDay? {
        get { targetDayISO.flatMap(LocalDay.init(iso:)) }
        set { targetDayISO = newValue?.iso }
    }

    public func total(on day: LocalDay) -> Double {
        (logs ?? []).filter { $0.dayISO == day.iso && $0.deletedAt == nil }.reduce(0) { $0 + $1.value }
    }

    /// The latest value logged on `day`, for trackers where only the last pick counts (mood).
    public func latest(on day: LocalDay) -> TrackerLog? {
        (logs ?? []).filter { $0.dayISO == day.iso && $0.deletedAt == nil }.max { $0.createdAt < $1.createdAt }
    }
}

@Model
public final class TrackerLog {
    public var id: UUID = UUID()
    public var dayISO: String = ""
    public var value: Double = 0
    /// For mood: the word picked, such as "calm".
    public var label: String?
    public var createdAt: Date = Date()
    public var deletedAt: Date?
    public var tracker: Tracker?

    public init(day: LocalDay, value: Double, label: String? = nil, tracker: Tracker) {
        self.dayISO = day.iso
        self.value = value
        self.label = label
        self.tracker = tracker
    }
}

/// Person pages are queries over the entries tagged with them.
@Model
public final class Person {
    public var id: UUID = UUID()
    public var name: String = ""
    public var about: String = ""
    public var birthdayData: Data?
    /// Only the one contact the user picked is read from Contacts.
    public var contactID: String?
    public var createdAt: Date = Date()
    public var deletedAt: Date?

    @Relationship(deleteRule: .nullify, inverse: \Entry.people)
    public var entries: [Entry]? = []

    public init(name: String, about: String = "", birthday: MonthDay? = nil) {
        self.name = name
        self.about = about
        self.birthdayData = BlobCoding.encode(birthday)
    }
}

extension Person {
    public var birthday: MonthDay? {
        get { BlobCoding.decode(MonthDay.self, from: birthdayData) }
        set { birthdayData = BlobCoding.encode(newValue) }
    }
}

/// A library of things: books, shows, films, games, recipes, places.
/// Named `LibraryCollection` because `Collection` is taken by the Swift standard library.
@Model
public final class LibraryCollection {
    public var id: UUID = UUID()
    public var title: String = ""
    public var styleRaw: String = CollectionStyle.shelf.rawValue
    /// User-named statuses, any number. The first is the default for new items.
    public var statuses: [String] = ["want to", "in progress", "finished"]
    public var sortOrder: Double = 0
    public var deletedAt: Date?

    @Relationship(deleteRule: .cascade, inverse: \CollectionItem.collection)
    public var items: [CollectionItem]? = []

    public init(title: String, style: CollectionStyle, statuses: [String]? = nil) {
        self.title = title
        self.styleRaw = style.rawValue
        if let statuses { self.statuses = statuses }
    }
}

extension LibraryCollection {
    public var style: CollectionStyle {
        get { CollectionStyle(rawValue: styleRaw) ?? .shelf }
        set { styleRaw = newValue.rawValue }
    }
}

@Model
public final class CollectionItem {
    public var id: UUID = UUID()
    public var title: String = ""
    public var creator: String?
    public var status: String = ""
    public var rating: Int?
    public var tags: [String] = []
    public var note: String = ""
    public var startedAt: Date?
    public var finishedAt: Date?
    /// A key for the cover cached on disk (books come from Open Library). Never the image itself.
    public var coverRef: String?
    public var createdAt: Date = Date()
    public var deletedAt: Date?

    public var collection: LibraryCollection?

    public init(title: String, creator: String? = nil, status: String, collection: LibraryCollection) {
        self.title = title
        self.creator = creator
        self.status = status
        self.collection = collection
    }
}

/// One notebook page.
@Model
public final class Page {
    public var id: UUID = UUID()
    public var dayISO: String = ""
    /// PKDrawing data. Kept out of the main table and synced as a CloudKit asset.
    @Attribute(.externalStorage) public var drawing: Data?
    public var typedText: String?
    public var parsedAt: Date?
    public var paper: String = "dot"
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var deletedAt: Date?

    @Relationship(deleteRule: .cascade, inverse: \CaptureLine.page)
    public var lines: [CaptureLine]? = []

    public init(day: LocalDay) {
        self.dayISO = day.iso
    }
}

/// Links a written line to what it became, so Mira's marks can show on the page.
@Model
public final class CaptureLine {
    public var id: UUID = UUID()
    public var text: String = ""
    public var boundsData: Data?
    public var confidence: Double = 1
    /// Mira's pencil mark beside the line, such as "petco is on your walk".
    public var mark: String = ""
    public var order: Int = 0
    public var page: Page?
    public var entry: Entry?

    public init(text: String, order: Int, confidence: Double = 1, page: Page? = nil) {
        self.text = text
        self.order = order
        self.confidence = confidence
        self.page = page
    }
}

extension CaptureLine {
    public var bounds: LineBounds? {
        get { BlobCoding.decode(LineBounds.self, from: boundsData) }
        set { boundsData = BlobCoding.encode(newValue) }
    }
}
