import SwiftUI

struct SavedQuotesView: View {
    @Environment(QuoteViewModel.self) private var quotes
    @Environment(LibraryViewModel.self) private var library
    @State private var layout = LibraryLayout.list
    @State private var editing: Quote?
    @State private var templates = ShareTemplateService.shared.cachedTemplates

    var body: some View {
        ScrollView {
            if quotes.userQuotes.isEmpty {
                VStack(spacing: 8) {
                    Text("quotes_empty_title")
                        .font(.system(.title3, design: .serif, weight: .medium))
                    Text("library_quotes_empty")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .padding(32)
            } else {
                collection
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
            }
        }
        .background(AppColors.background)
        .navigationTitle("library_quotes")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    LibraryLayoutPicker(layout: $layout)
                } label: {
                    Label("library_view", systemImage: "ellipsis")
                }
            }
        }
        .libraryData()
        .task {
            if let loaded = try? await ShareTemplateService.shared.getTemplates(), !Task.isCancelled {
                templates = loaded
            }
        }
        // Keep presentation outside the lazy rows, even when a save refreshes the collection.
        .sheet(item: $editing) { quote in
            QuoteTemplateEditorSheet(quote: quote, templates: $templates)
                .presentationDetents([.fraction(0.78), .large])
                .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder
    private var collection: some View {
        switch layout {
        case .list:
            let books = Dictionary(uniqueKeysWithValues: library.userBooks.map { ($0.userBookId, $0) })
            let items = quotes.userQuotes
            LazyVStack(alignment: .leading, spacing: 14) {
                ForEach(items.enumerated(), id: \.element.id) { index, quote in
                    // Keep the original chronology, sharing the heading only for consecutive quotes.
                    if index == 0 || items[index - 1].userBookId != quote.userBookId {
                        bookHeading(quote, book: books[quote.userBookId])
                            .padding(.top, index == 0 ? 0 : 14)
                    }
                    card(quote)
                }
            }
        case .grid:
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 16, alignment: .top)], spacing: 18) {
                ForEach(quotes.userQuotes) { quote in card(quote) }
            }
        case .carousel:
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 16) {
                    ForEach(quotes.userQuotes) { quote in
                        card(quote)
                            .containerRelativeFrame(.horizontal) { width, _ in
                                min(420, max(0, width - 24))
                            }
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollClipDisabled()
        }
    }

    private func card(_ quote: Quote) -> some View {
        LibraryQuoteHighlightCard(
            quote: quote,
            template: ShareTemplateDefinition.resolve(quote.templateId, in: templates),
            showsSource: layout != .list
        ) {
            AppHaptics.action()
            editing = quote
        }
    }

    @ViewBuilder
    private func bookHeading(_ quote: Quote, book: UserLibraryBook?) -> some View {
        let title = book?.book.title ?? quote.sourceTitle
        let authors = book?.authorLine ?? ""
        let heading = HStack(spacing: 14) {
            ShelfBookCover(url: book?.edition.coverUrl ?? quote.coverURL,
                           title: title, authors: authors, width: 44)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                if !authors.isEmpty { Text(authors).font(.subheadline).foregroundStyle(.secondary) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if book != nil {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
        .accessibilityAddTraits(.isHeader)

        if let book {
            NavigationLink {
                LibraryBookDetailView(bookDetail: book)
            } label: {
                heading
            }
            .buttonStyle(.plain)
        } else {
            // Quotes remain available after removing their source from the library.
            heading
        }
    }
}
