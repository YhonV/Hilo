import SwiftUI

struct HomeReadingSection: View {
    let books: [UserLibraryBook]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("profile_currently_reading")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)

            if books.count == 1, let book = books.first {
                HomeReadingBook(book: book)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 20) {
                        ForEach(books, id: \.userBookId) { book in
                            HomeReadingBook(book: book)
                                .containerRelativeFrame(.horizontal) { width, _ in
                                    max(0, width - 32)
                                }
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollClipDisabled()
            }
        }
    }
}

private struct HomeReadingBook: View {
    let book: UserLibraryBook
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showsProgressEditor = false

    private var totalPages: Int? {
        guard let total = book.edition.numberOfPages, total > 0 else { return nil }
        return total
    }

    private var pagesRead: Int {
        let page = max(0, book.currentPage ?? 0)
        return totalPages.map { min(page, $0) } ?? page
    }

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
            : AnyLayout(HStackLayout(spacing: 20))
        layout {
            NavigationLink {
                LibraryBookDetailView(bookDetail: book)
            } label: {
                ShelfBookCover(url: book.edition.coverUrl, title: book.book.title,
                              authors: book.authorLine, width: 116)
            }
            .buttonStyle(.plain)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 12) {
                NavigationLink {
                    LibraryBookDetailView(bookDetail: book)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(book.book.title)
                            .font(.system(.title3, design: .serif, weight: .semibold))
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 3)
                        Text(book.authorLine)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 5) {
                    if let totalPages {
                        ProgressView(value: Double(pagesRead), total: Double(totalPages))
                            .tint(AppColors.accent)
                            .accessibilityHidden(true)
                        Text(String(format: String(localized: "reading_page_position"), pagesRead, totalPages))
                    } else {
                        Text(String(format: String(localized: "reading_page_number"), pagesRead))
                    }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)

                Button {
                    AppHaptics.action()
                    showsProgressEditor = true
                } label: {
                    Text("reading_update_progress")
                        .font(.subheadline.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(AppColors.accentSurface, in: Capsule())
                }
                .buttonStyle(.plain)
                .foregroundStyle(AppColors.accent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(isPresented: $showsProgressEditor) {
            ReadingActionSheetView(bookDetail: book)
                .presentationDetents([.height(380), .large])
                .presentationDragIndicator(.visible)
        }
    }
}
