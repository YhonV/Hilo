import SwiftUI

struct ProfilePersonalSections: View {
    @Environment(LibraryViewModel.self) private var library
    @Environment(QuoteViewModel.self) private var quotes
    @Environment(\.dynamicTypeSize) private var typeSize
    let userID: UUID
    @State private var choices: ProfileChoices
    @State private var picker: ProfilePicker?

    init(userID: UUID) {
        self.userID = userID
        _choices = State(initialValue: ProfileChoices.load(for: userID))
    }

    var body: some View {
        let favorites = choices.books(in: library.userBooks)
        let featured = quotes.userQuotes.first { $0.id == choices.quoteID }
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 10) {
                heading(.favorites, canSelect: !library.userBooks.isEmpty, hasSelection: !favorites.isEmpty)
                if favorites.isEmpty {
                    Text(library.userBooks.isEmpty ? "profile_add_books" : "profile_favorite_hint")
                        .foregroundStyle(.secondary)
                } else {
                    ProfileBookShelf(books: favorites)
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                heading(.quote, canSelect: !quotes.userQuotes.isEmpty, hasSelection: featured != nil)
                if let featured {
                    FeaturedQuote(quote: featured, book: library.userBooks.first { $0.userBookId == featured.userBookId })
                        .id(featured.id)
                } else {
                    Text(quotes.userQuotes.isEmpty ? "profile_add_quote" : "profile_quote_hint")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .sheet(item: $picker) { kind in
            ProfileSelectionSheet(kind: kind, choices: choices) { value in
                choices = value
                value.save(for: userID)
            }
        }
    }

    private func heading(_ kind: ProfilePicker, canSelect: Bool, hasSelection: Bool) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        return layout {
            Text(kind.title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
            if canSelect {
                Button {
                    picker = kind
                } label: {
                    Text(hasSelection ? "common_edit" : "profile_choose")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppColors.accent)
                        .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityLabel(Text(kind.action))
                .accessibilityIdentifier("profile.\(kind.rawValue)")
            }
        }
    }
}

private struct FeaturedQuote: View {
    let quote: Quote
    let book: UserLibraryBook?
    @State private var expanded = false

    var body: some View {
        let preview = quote.preview
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: "“\(expanded ? quote.fullText : preview.text)”")
                .font(.system(.title2, design: .serif))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            if preview.isTruncated {
                Button(expanded ? String(localized: "show_less") : String(localized: "show_more")) {
                    expanded.toggle()
                }
                .font(.subheadline.weight(.medium))
            }
            VStack(alignment: .leading, spacing: 3) {
                if let book { Text(book.authorLine).font(.subheadline.weight(.semibold)) }
                Text(book?.book.title ?? quote.sourceTitle).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.leading, 16)
        .overlay(alignment: .leading) {
            Capsule().fill(AppColors.accent.opacity(0.55)).frame(width: 2)
        }
    }
}

private enum ProfilePicker: String, Identifiable {
    case favorites, quote
    var id: Self { self }
    var title: LocalizedStringKey {
        self == .favorites ? "profile_favorites" : "profile_featured"
    }
    var action: LocalizedStringKey {
        self == .favorites ? "profile_choose_books" : "profile_choose_quote"
    }
}

private struct ProfileSelectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(LibraryViewModel.self) private var library
    @Environment(QuoteViewModel.self) private var quotes
    let kind: ProfilePicker
    @State var choices: ProfileChoices
    let save: (ProfileChoices) -> Void
    @State private var search = ""

    var body: some View {
        NavigationStack {
            List {
                switch kind {
                case .favorites:
                    let books = search.isEmpty ? library.userBooks : library.userBooks.filter { matches($0.book.title, $0.authorLine) }
                    if books.isEmpty { ContentUnavailableView.search(text: search) }
                    ForEach(books, id: \.userBookId) { book in
                        bookButton(book)
                    }
                case .quote:
                    let filtered = search.isEmpty ? quotes.userQuotes : quotes.userQuotes.filter { matches($0.content, $0.sourceTitle) }
                    if choices.quoteID != nil && search.isEmpty {
                        Button("profile_unpin") { choices.quoteID = nil }
                    }
                    if filtered.isEmpty { ContentUnavailableView.search(text: search) }
                    ForEach(filtered) { quote in
                        quoteButton(quote)
                    }
                }
            }
            .listStyle(.plain)
            .searchable(text: $search)
            .navigationTitle(kind.action)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common_cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("common_save") {
                        save(choices)
                        dismiss()
                    }
                    .accessibilityIdentifier("profile.save")
                }
            }
        }
        .tint(AppColors.accent)
    }

    private func matches(_ first: String, _ second: String) -> Bool {
        first.localizedStandardContains(search) || second.localizedStandardContains(search)
    }

    private func bookButton(_ book: UserLibraryBook) -> some View {
        let selected = choices.favorites.contains(book.userBookId)
        return Button {
            if selected {
                choices.favorites.removeAll { $0 == book.userBookId }
            } else {
                choices.favorites.append(book.userBookId)
            }
        } label: {
            HStack(spacing: 14) {
                ShelfBookCover(url: book.edition.coverUrl, title: book.book.title, authors: book.authorLine, width: 42)
                VStack(alignment: .leading, spacing: 4) {
                    Text(book.book.title).font(.headline)
                    Text(book.authorLine).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                checkmark(selected)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("profile.book.\(book.userBookId)")
    }

    private func quoteButton(_ quote: Quote) -> some View {
        let selected = choices.quoteID == quote.id
        return Button {
            choices.quoteID = selected ? nil : quote.id
        } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(quote.fullText).font(.system(.body, design: .serif))
                    Text(quote.sourceTitle).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                checkmark(selected)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("profile.quote.\(quote.id)")
    }

    private func checkmark(_ selected: Bool) -> some View {
        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
            .font(.title3)
            .foregroundStyle(selected ? AppColors.accent : Color.secondary)
            .accessibilityHidden(true)
    }
}
