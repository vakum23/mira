import SwiftUI

/// What an empty page says: that nothing is here yet, one line on what goes here, and its add
/// button, so it is never a dead end (build 14, 5.44; extends 5.12).
public struct EmptyShelf: View {
    let words: EmptyWords
    let add: () -> Void

    public init(_ words: EmptyWords, add: @escaping () -> Void) {
        self.words = words
        self.add = add
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(words.none).font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.pencil)
            Text(words.what).font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.sub)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: add) {
                HStack(spacing: 6) { LineIcon(.plus, size: 12); Text(words.add) }
            }
            .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The words of each empty page: what isn't here, what goes here, and the button.
public struct EmptyWords: Equatable, Sendable {
    public let none: String
    public let what: String
    public let add: String

    public static let collections = EmptyWords(none: "No collections yet.",
                                               what: "Keep the books, films, plants or anything else you want to track.",
                                               add: "Add a collection")
    public static let people = EmptyWords(none: "No people yet.",
                                          what: "The people in your life, with their birthdays and what you wrote about them.",
                                          add: "Add a person")
    public static let notes = EmptyWords(none: "No notes yet.",
                                         what: "Ideas and thoughts, from your pages or written here, kept by topic.",
                                         add: "Add a note")
    public static let lists = EmptyWords(none: "No lists yet.",
                                         what: "Lists to tick off: shopping, packing, anything you check as you go.",
                                         add: "Add a list")
    public static let projects = EmptyWords(none: "No projects yet.",
                                            what: "Bigger things you're working towards, with their steps and a deadline if you like.",
                                            add: "Add a project")

    public static let all: [EmptyWords] = [.collections, .people, .notes, .lists, .projects]
}
