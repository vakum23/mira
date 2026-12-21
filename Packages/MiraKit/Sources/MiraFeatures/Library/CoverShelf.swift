import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

/// Every cover on show, ready before its cell is. Pictures are read and drawn small away from the
/// main thread and kept in memory; opening a collection fetches the ones it lacks, a few at a time,
/// and looks up books that came without one. A miss is remembered for a few days (`CoverMisses`).
@MainActor
final class CoverShelf {
    static let shared = CoverShelf()

    /// A picture that was made once and never changes, so it can cross threads.
    private struct Picture: @unchecked Sendable { let cg: CGImage }
    private final class Box { let image: Image; init(_ i: Image) { image = i } }

    private let memory: NSCache<NSString, Box> = { let c = NSCache<NSString, Box>(); c.countLimit = 500; return c }()
    private var loading: [String: Task<Picture?, Never>] = [:]
    private var lookingUp: Set<UUID> = []

    /// Tall enough for a cover in the grid or a sheet, on any screen.
    private nonisolated static let longSide = 540

    /// The cover, if it's ready now.
    func ready(_ ref: String?) -> Image? { ref.flatMap { memory.object(forKey: $0 as NSString)?.image } }

    /// The cover from memory, this device or its catalogue. Two cells asking share one answer.
    func load(_ ref: String?) async -> Image? {
        guard let ref else { return nil }
        if let image = ready(ref) { return image }
        guard !CoverMisses.isRecent(ref) else { return nil }
        let task = loading[ref] ?? Task.detached(priority: .userInitiated) {
            guard let data = await OpenLibrary.shared.cover(ref) else { return nil }
            return PlatformImage.cgImage(data, longSide: Self.longSide).map { Picture(cg: $0) }
        }
        loading[ref] = task
        let picture = await task.value
        loading[ref] = nil
        guard let picture else { return nil }
        return keep(picture, ref)
    }

    /// Puts the covers already on this device in memory at once, so the first screen of a
    /// collection opens with them. A few only: this one waits.
    func warm(_ refs: [String]) {
        for ref in refs.prefix(12) where ready(ref) == nil {
            if let data = OpenLibrary.cached(ref), let cg = PlatformImage.cgImage(data, longSide: Self.longSide) {
                keep(Picture(cg: cg), ref)
            }
        }
    }

    /// Gets a collection's covers ready, top first, then looks for the books that have none.
    /// Stops when the collection closes.
    func prepare(_ items: [CollectionItem], in session: MiraSession) async {
        let refs = items.compactMap(\.coverRef).filter { ready($0) == nil && !CoverMisses.isRecent($0) }
        await withTaskGroup(of: Void.self) { group in
            for (i, ref) in refs.enumerated() {
                // Four at a time, so the catalogue isn't flooded and scrolling never waits.
                if i >= 4 { await group.next() }
                if Task.isCancelled { break }
                group.addTask { _ = await self.load(ref) }
            }
        }
        for item in items {
            // Offline or busy: leave the rest for next time.
            guard !Task.isCancelled, await lookUp(item, in: session) else { return }
        }
    }

    /// A book with no cover, or whose cover has gone, is looked up by its number, else by title and
    /// author. Being offline isn't a miss: Mira asks again next time.
    /// False when the catalogue can't be asked right now.
    private func lookUp(_ item: CollectionItem, in session: MiraSession) async -> Bool {
        guard item.itemType == .book || item.itemType == .manga, item.photo == nil, item.deletedAt == nil,
              item.coverRef.map({ CoverMisses.isRecent($0) }) ?? true else { return true }
        let key = "find:\(item.id.uuidString)"
        guard !CoverMisses.isRecent(key), lookingUp.insert(item.id).inserted else { return true }
        defer { lookingUp.remove(item.id) }
        let title = item.title, creator = item.creator ?? "", old = item.coverRef
        var asks: [(words: String, sure: Bool)] = []
        if let isbn = ISBN.find(in: item.sourceID) ?? ISBN.find(in: item.link) { asks.append(("isbn:\(isbn)", true)) }
        if !creator.isEmpty { asks.append(("\(title) \(creator)", false)) }
        asks.append((title, false))
        for ask in asks {
            let found = await Catalogues().find(ask.words, in: .openLibrary, type: .book)
            guard !Task.isCancelled, found.problem == nil else { return false }
            let good = found.matches.filter { $0.coverRef != nil && $0.coverRef != old
                && (ask.sure || (BookMatching.same(title, $0.title) && BookMatching.sameAuthor(creator, $0.creator))) }
            guard let ref = good.first?.coverRef, await load(ref) != nil else { continue }
            // She may have deleted it, or picked a cover, while Mira was asking.
            guard item.deletedAt == nil, item.coverRef == old else { return true }
            session.performQuietly { $0.setCover(item, ref) }
            return true
        }
        CoverMisses.remember(key)
        return true
    }

    @discardableResult
    private func keep(_ p: Picture, _ ref: String) -> Image {
        let image = Image(decorative: p.cg, scale: 1)
        memory.setObject(Box(image), forKey: ref as NSString)
        return image
    }
}

/// A thing's cover, filling the frame it's given: her photo, else its cover, else one Mira draws with
/// the title and author on a coloured cover. Never a blank card.
struct ThingCover: View {
    let item: CollectionItem
    var style: CollectionStyle = .shelf
    @State private var loaded: (ref: String, image: Image)?

    private var image: Image? {
        if let photo = PhotoData.image(item.photo) { return photo }
        // Only this thing's own cover, when the cell is reused for another.
        if let loaded, loaded.ref == item.coverRef { return loaded.image }
        return CoverShelf.shared.ready(item.coverRef)
    }

    var body: some View {
        ZStack {
            CoverFront(title: item.title.emojiSpaced, creator: item.creator, style: style)
            if let image {
                Color.clear.overlay { image.resizable().scaledToFill() }.clipped()
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .task(id: item.coverRef) {
            guard let ref = item.coverRef, let cover = await CoverShelf.shared.load(ref) else { return }
            loaded = (ref, cover)
        }
        .accessibilityHidden(true)
    }
}
