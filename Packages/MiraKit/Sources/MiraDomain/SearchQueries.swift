import Foundation
import SwiftData
import MiraCore
import MiraModel

/// A search result with the thing it points at, so a tap can open it.
public enum SearchTarget {
    case entry(Entry)
    case person(Person)
    case collection(LibraryCollection)
    case item(CollectionItem)
    case project(Project)
}

extension Queries {
    /// Everything searchable, as plain docs.
    public func searchDocs() -> [SearchDoc] {
        var docs: [SearchDoc] = []
        let entries = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        for e in entries {
            docs.append(SearchDoc(id: "e:\(e.id.uuidString)", kind: e.kind == .note ? .note : .item,
                                  title: e.title, body: [e.body, e.topic ?? "", e.project?.title ?? ""].joined(separator: " "),
                                  day: e.day))
        }
        for p in (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? [] {
            docs.append(SearchDoc(id: "p:\(p.id.uuidString)", kind: .person, title: p.name, body: p.about))
        }
        for c in collections() {
            docs.append(SearchDoc(id: "c:\(c.id.uuidString)", kind: .collection, title: c.title))
            for i in items(in: c) {
                docs.append(SearchDoc(id: "i:\(i.id.uuidString)", kind: .collection, title: i.title,
                                      body: [i.creator ?? "", i.note, i.tags.joined(separator: " "), c.title].joined(separator: " ")))
            }
        }
        for p in projects() {
            docs.append(SearchDoc(id: "j:\(p.id.uuidString)", kind: .project, title: p.title, body: p.why, day: p.deadline))
        }
        return docs
    }

    /// Finds what a search doc points at.
    public func target(of doc: SearchDoc) -> SearchTarget? {
        let parts = doc.id.split(separator: ":", maxSplits: 1)
        guard parts.count == 2, let uuid = UUID(uuidString: String(parts[1])) else { return nil }
        switch parts[0] {
        case "e":
            return (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate { $0.id == uuid })).first).map(SearchTarget.entry)
        case "p":
            return (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.id == uuid })).first).map(SearchTarget.person)
        case "c":
            return (try? context.fetch(FetchDescriptor<LibraryCollection>(predicate: #Predicate { $0.id == uuid })).first).map(SearchTarget.collection)
        case "i":
            return (try? context.fetch(FetchDescriptor<CollectionItem>(predicate: #Predicate { $0.id == uuid })).first).map(SearchTarget.item)
        case "j":
            return (try? context.fetch(FetchDescriptor<Project>(predicate: #Predicate { $0.id == uuid })).first).map(SearchTarget.project)
        default:
            return nil
        }
    }

    public func search(_ text: String, kinds: Set<SearchKind> = Set(SearchKind.allCases), today: LocalDay,
                       weekStart: Weekday = .monday) -> [SearchHit] {
        Search.run(text, in: searchDocs(), kinds: kinds, today: today, weekStart: weekStart)
    }
}
