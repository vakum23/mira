import Foundation
import MiraDesign

/// The mira:// links widgets, complications and intents open. Each keeps the id it carries and
/// opens that thing, not just its place:
/// - a place: "mira://today", "mira://calendar"
/// - one thing: "mira://tracker/<id>" (its sheet on Today), "mira://tracker/<id>/finish"
///   ("Mark as finished?"), "mira://project/<id>", "mira://habit/<id>", "mira://habits",
///   "mira://note/<id>", "mira://page/<id>", "mira://item/<id>", "mira://collection/<id>",
///   "mira://person/<id>"
/// - a way to jot something down: "mira://capture/speak"
public enum MiraLink: Equatable {
    case place(Place)
    /// A place, opened on one thing in it.
    case open(Place, MiraSession.Opening)
    case write, speak, photo

    public init?(_ url: URL) {
        guard url.scheme == "mira", let host = url.host() else { return nil }
        let parts = Array(url.pathComponents.dropFirst())
        let id = parts.first.flatMap(UUID.init(uuidString:))
        switch host {
        case "capture":
            switch parts.first {
            case "speak": self = .speak
            case "snap", "scan": self = .photo
            default: self = .write
            }
        case "tracker":
            guard let id else { self = .place(.today); return }
            self = .open(.today, .tracker(id, finish: parts.dropFirst().first == "finish"))
        case "project": self = id.map { .open(.vision, .project($0)) } ?? .place(.vision)
        case "habit": self = id.map { .open(.vision, .habit($0)) } ?? .open(.vision, .habits)
        case "habits": self = .open(.vision, .habits)
        case "anytime": self = .open(.vision, .anytime)
        case "note": self = id.map { .open(.library, .note($0)) } ?? .place(.library)
        case "page": self = id.map { .open(.library, .page($0)) } ?? .place(.library)
        case "item": self = id.map { .open(.library, .item($0)) } ?? .place(.library)
        case "collection": self = id.map { .open(.library, .collection($0)) } ?? .open(.library, .collections)
        case "person": self = id.map { .open(.library, .person($0)) } ?? .open(.library, .people)
        default:
            guard let p = Place(rawValue: host) else { return nil }
            self = .place(p)
        }
    }
}
