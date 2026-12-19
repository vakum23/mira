import Foundation

/// The mira:// links widgets open: a place ("mira://today", "mira://tracker/<id>" opens Today,
/// "mira://project" opens Vision), or a way to jot something down ("mira://capture/speak").
public enum MiraLink: Equatable {
    case place(Place)
    case write, speak, photo

    public init?(_ url: URL) {
        guard url.scheme == "mira", let host = url.host() else { return nil }
        switch host {
        case "capture":
            switch url.pathComponents.dropFirst().first {
            case "speak": self = .speak
            case "snap", "scan": self = .photo
            default: self = .write
            }
        case "tracker": self = .place(.today)
        case "project": self = .place(.vision)
        default:
            guard let p = Place(rawValue: host) else { return nil }
            self = .place(p)
        }
    }
}
