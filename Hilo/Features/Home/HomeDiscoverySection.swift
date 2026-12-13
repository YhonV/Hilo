import SwiftUI

struct HomeDiscoverySection: View {
    let userID: UUID
    let books: [UserLibraryBook]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var model = HomeDiscoveryViewModel()

    private var libraryKey: String {
        userID.uuidString + books.map { $0.bookId.uuidString }.sorted().joined()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("home_discovery_title")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button {
                    Task { await model.load(userID: userID, books: books, force: true) }
                } label: {
                    Group {
                        if model.isLoading {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                }
                .foregroundStyle(AppColors.accent)
                .disabled(model.isLoading)
                .accessibilityLabel("search_discover_refresh")
            }

            if model.suggestions.isEmpty {
                if model.isLoading {
                    HStack(spacing: 18) {
                        ForEach(0..<3, id: \.self) { _ in
                            Rectangle().fill(.quaternary).aspectRatio(2.0 / 3, contentMode: .fit)
                        }
                    }
                    .accessibilityHidden(true)
                } else {
                    Text(model.failed ? String(localized: "home_discovery_error")
                                      : String(localized: "home_discovery_empty"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 18) {
                        ForEach(model.suggestions) { suggestion in
                            NavigationLink {
                                BookDetailView(book: suggestion.book)
                            } label: {
                                let authors = suggestion.book.authors.joined(separator: ", ")
                                VStack(alignment: .leading, spacing: 4) {
                                    ShelfBookCover(url: suggestion.book.cover, title: suggestion.book.title,
                                                  authors: authors, width: 124)
                                        .padding(.bottom, 7)
                                    Text(suggestion.book.title)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                                    Text(authors)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                                }
                                .frame(width: 124, alignment: .leading)
                                .multilineTextAlignment(.leading)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollClipDisabled()
            }

            if !model.favoriteGenres.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 20) {
                        ForEach(model.favoriteGenres, id: \.self) { genre in
                            NavigationLink {
                                GenreBooksView(genre: genre)
                            } label: {
                                Text(genre.localizedName)
                                    .font(.subheadline.weight(.medium))
                                    .frame(minHeight: 44)
                            }
                        }
                    }
                }
            }
        }
        .task(id: libraryKey) {
            await model.load(userID: userID, books: books)
        }
    }
}
