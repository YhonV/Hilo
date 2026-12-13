import SwiftUI

struct HomeMemoryCard: View {
    let memory: ReadingMemory
    let book: UserLibraryBook
    var isExample = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var expanded = false

    private var heading: String {
        switch memory.anniversary {
        case .year: String(localized: "home_memory_year")
        case .sixMonths: String(localized: "home_memory_six_months")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            let headingLayout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
            headingLayout {
                Text("home_memory_title")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
                Text(heading)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppColors.accent)
            }

            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                : AnyLayout(HStackLayout(spacing: 20))
            layout {
                VStack(alignment: .leading, spacing: 16) {
                    quotation
                    if isExample {
                        attribution
                    } else {
                        NavigationLink {
                            LibraryBookDetailView(bookDetail: book)
                        } label: {
                            attribution
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if isExample {
                    cover
                } else {
                    NavigationLink {
                        LibraryBookDetailView(bookDetail: book)
                    } label: {
                        cover
                    }
                    .buttonStyle(.plain)
                    .accessibilityHidden(true)
                }
            }
        }
    }

    private var cover: some View {
        ShelfBookCover(url: book.edition.coverUrl, title: book.book.title, authors: book.authorLine, width: 104)
    }

    private var attribution: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(book.book.title).font(.subheadline.weight(.semibold))
            Text(book.authorLine).font(.subheadline)
            Text(memory.quote.createdAt, format: .dateTime.day().month(.wide).year())
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var quotation: some View {
        let content = memory.quote.content.trimmingCharacters(in: .whitespacesAndNewlines)
        let preview = String(content.prefix(160))
        let excerpt = expanded || preview == content ? content : preview + "…"
        return VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: "“\(excerpt)”")
                .font(.system(content.count > 75 ? .title3 : .title, design: .serif))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            if preview != content {
                Button(expanded ? String(localized: "show_less") : String(localized: "show_more")) {
                    expanded.toggle()
                }
                .font(.subheadline.weight(.medium))
                .tint(AppColors.accent)
                .frame(minHeight: 44)
            }
        }
    }
}

#if DEBUG
extension UserLibraryBook {
    static let memoryExample = UserLibraryBook(
        userBookId: ReadingMemory.exampleQuote.userBookId, userId: UUID(), bookId: UUID(), editionId: UUID(),
        statusId: 2, currentPage: nil, startedAt: nil, finishedAt: nil,
        book: LibraryBook(title: "El misterio de Salem's Lot", bookAuthors: [
            LibraryBookAuthor(author: LibraryAuthor(name: "Stephen King"))
        ]),
        edition: LibraryBookEdition(isbn: nil, numberOfPages: nil, publisher: nil, publishedDate: nil, coverUrl: nil),
        status: LibraryStatus(name: "read")
    )
}

#Preview("Un día como hoy") {
    let memory = ReadingMemory(quote: ReadingMemory.exampleQuote, anniversary: .sixMonths)
    NavigationStack {
        HomeMemoryCard(memory: memory, book: .memoryExample, isExample: true)
            .padding(20)
            .frame(maxHeight: .infinity)
            .background(AppColors.background)
    }
    .environment(LibraryViewModel())
    .environment(QuoteViewModel())
    .environment(\.locale, Locale(identifier: "es_CL"))
}
#endif
