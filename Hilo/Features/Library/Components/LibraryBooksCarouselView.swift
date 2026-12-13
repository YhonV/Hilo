import SwiftUI

struct LibraryBooksCarouselView: View {
    let userLibraryBooks: [UserLibraryBook]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 22) {
                ForEach(userLibraryBooks, id: \.userBookId) { book in
                    LibraryBookRow(book: book, coverWidth: 100)
                        .containerRelativeFrame(.horizontal) { width, _ in
                            min(360, max(0, width - 32))
                        }
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollClipDisabled()
    }
}

struct LibraryBookRow: View {
    let book: UserLibraryBook
    var coverWidth: CGFloat = 64
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationLink {
            LibraryBookDetailView(bookDetail: book)
        } label: {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                : AnyLayout(HStackLayout(spacing: 16))
            layout {
                ShelfBookCover(url: book.edition.coverUrl, title: book.book.title,
                               authors: book.authorLine, width: coverWidth)
                VStack(alignment: .leading, spacing: 6) {
                    Text(book.book.title)
                        .font(.headline)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 3)
                    Text(book.authorLine)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    LibraryBookStatus(book: book)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
