import SwiftUI

struct ProfileYearShelf: View {
    let summary: ProfileReadingSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            NavigationLink {
                ProfileHistory(summary: summary)
            } label: {
                ProfileSectionTitle(title: String(format: String(localized: "profile_year"), summary.year))
            }
            .buttonStyle(.plain)
            .accessibilityHint("profile_history")
            .accessibilityIdentifier("profile.history")

            if summary.thisYear.isEmpty {
                Text("profile_year_empty").foregroundStyle(.secondary)
            } else if summary.thisYear.count == 1, let item = summary.thisYear.first {
                ProfileHistoryRow(item: item, width: 88)
            } else {
                ProfileBookShelf(books: summary.thisYear.map(\.book))
            }
        }
    }
}

struct ProfileBookShelf: View {
    let books: [UserLibraryBook]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 17) {
                ForEach(books, id: \.userBookId) { book in
                    NavigationLink {
                        LibraryBookDetailView(bookDetail: book)
                    } label: {
                        ShelfBookCover(url: book.edition.coverUrl, title: book.book.title,
                                       authors: book.authorLine, width: 92)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(book.book.title + ", " + book.authorLine))
                }
            }
            .scrollTargetLayout()
        }
        .scrollClipDisabled()
        .scrollTargetBehavior(.viewAligned)
    }
}

struct ProfileHistory: View {
    let summary: ProfileReadingSummary

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                ForEach(summary.history.enumerated(), id: \.element.book.userBookId) { index, item in
                    if index == 0 || year(item) != year(summary.history[index - 1]) {
                        Text(year(item)).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                    }
                    ProfileHistoryRow(item: item, width: 60)
                }
            }
            .padding(20)
        }
        .overlay {
            if summary.history.isEmpty {
                ContentUnavailableView("library_empty_read_title", systemImage: "book.closed",
                                       description: Text("library_empty_read_description"))
            }
        }
        .background(AppColors.background)
        .navigationTitle("profile_history")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func year(_ item: ProfileReadingSummary.Completion) -> String {
        item.date?.formatted(.dateTime.year()) ?? String(localized: "profile_undated")
    }
}

private struct ProfileHistoryRow: View {
    let item: ProfileReadingSummary.Completion
    let width: CGFloat
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let book = item.book
        NavigationLink {
            LibraryBookDetailView(bookDetail: book)
        } label: {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                : AnyLayout(HStackLayout(spacing: 18))
            layout {
                ShelfBookCover(url: book.edition.coverUrl, title: book.book.title,
                               authors: book.authorLine, width: width)
                VStack(alignment: .leading, spacing: 5) {
                    Text(book.book.title).font(.headline)
                    Text(book.authorLine).font(.subheadline).foregroundStyle(.secondary)
                    if let date = item.date {
                        Text(date, format: .dateTime.day().month(.wide).year())
                            .font(.footnote.weight(.medium)).foregroundStyle(AppColors.accent)
                            .padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
