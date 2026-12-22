import SwiftUI

/// A title that shares its row with trailing things (a count, a date, a button): all on one line
/// while every part fits whole, else the title takes the whole width on its own lines and the rest
/// goes on the line under it. A title is never squeezed to a word a line beside "4 projects" and
/// "+ New project" (astrid's area page, Dec 21).
///
/// Built on `Fits`, so it is safe in lists and on iPad rotation.
public struct TitleRow<Title: View, Meta: View, Trailing: View>: View {
    let spacing: CGFloat
    let title: Title
    let meta: Meta
    let trailing: Trailing

    /// - Parameters:
    ///   - title: the name, styled by the caller.
    ///   - meta: quiet words after it ("4 projects"); under the title when it doesn't fit.
    ///   - trailing: buttons or a date at the row's end; on the line under the title, at its end,
    ///     when it doesn't fit.
    public init(spacing: CGFloat = 10, @ViewBuilder title: () -> Title, @ViewBuilder meta: () -> Meta = { EmptyView() },
                @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.spacing = spacing
        self.title = title()
        self.meta = meta()
        self.trailing = trailing()
    }

    public var body: some View {
        Fits {
            HStack(alignment: .firstTextBaseline, spacing: spacing) {
                title
                meta
                Spacer(minLength: 8)
                trailing
            }
        } narrow: {
            VStack(alignment: .leading, spacing: 4) {
                title.fixedSize(horizontal: false, vertical: true)
                if Meta.self != EmptyView.self || Trailing.self != EmptyView.self {
                    HStack(alignment: .firstTextBaseline, spacing: spacing) {
                        meta.fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        trailing
                    }
                }
            }
        }
    }
}
