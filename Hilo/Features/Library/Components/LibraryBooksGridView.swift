import SwiftUI

struct LibraryBooksGridView: View {
    let books: [UserLibraryBook]
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var columns: [GridItem] {
        if typeSize.isAccessibilitySize {
            return [GridItem(.adaptive(minimum: 240), spacing: 18, alignment: .top)]
        }
        if sizeClass == .compact {
            return Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .top),
                         count: typeSize >= .xxLarge ? 2 : 3)
        }
        return [GridItem(.adaptive(minimum: 140), spacing: 18, alignment: .top)]
    }

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 22) {
            ForEach(books, id: \.userBookId) { book in
                NavigationLink {
                    LibraryBookDetailView(bookDetail: book)
                } label: {
                    VStack(alignment: .leading, spacing: 9) {
                        Color.clear.aspectRatio(2.0 / 3, contentMode: .fit)
                            .frame(maxWidth: typeSize.isAccessibilitySize ? 152 : .infinity)
                            .overlay {
                                GeometryReader { proxy in
                                    ShelfBookCover(url: book.edition.coverUrl, title: book.book.title,
                                                   authors: book.authorLine, width: proxy.size.width)
                                }
                            }
                        if typeSize.isAccessibilitySize {
                            Text(book.book.title).font(.headline)
                            Text(book.authorLine).foregroundStyle(.secondary)
                        }
                        LibraryBookStatus(book: book)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .multilineTextAlignment(.leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(book.book.title + ", " + book.authorLine))
                .accessibilityValue(Text(book.libraryStatusText))
            }
        }
    }
}

struct LibraryBookStatus: View {
    let book: UserLibraryBook

    var body: some View {
        HStack(spacing: 6) {
            if let fraction = book.readingFraction {
                Text(fraction, format: .percent.precision(.fractionLength(0)))
                    .foregroundStyle(AppColors.accent)
                    .monospacedDigit()
                ProgressView(value: fraction)
                    .tint(AppColors.accent)
                    .accessibilityHidden(true)
            } else {
                if book.statusId == BookStatus.read.id {
                    Image(systemName: "checkmark").accessibilityHidden(true)
                }
                Text(book.libraryStatusText)
            }
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(.secondary)
    }
}
