import SwiftUI

struct LibraryView: View {

    @Environment(QuoteViewModel.self) private var quoteViewModel
    @Environment(LibraryViewModel.self) private var libraryViewModel
    @State private var showsQuotesGrid = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        // MARK: - Leyendo, leídos y por leer
                        VStack(spacing: 16) {
                            LibraryBooksSectionView(userLibraryBooks: libraryViewModel.userBooks)

                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Text(String(localized: "quotes_yours"))
                                        .font(.headline)

                                    Spacer()

                                    if !quoteViewModel.userQuotes.isEmpty {
                                        Button {
                                            AppHaptics.selection()
                                            showsQuotesGrid.toggle()
                                        } label: {
                                            Label(
                                                showsQuotesGrid
                                                    ? String(localized: "collection_show_carousel")
                                                    : String(localized: "quotes_show_grid"),
                                                systemImage: showsQuotesGrid
                                                    ? "rectangle.portrait.on.rectangle.portrait"
                                                    : "square.grid.2x2"
                                            )
                                            .labelStyle(.iconOnly)
                                            .font(.body.weight(.medium))
                                            .frame(width: 28, height: 28)
                                        }
                                        .buttonStyle(.glass)
                                        .buttonBorderShape(.circle)
                                        .controlSize(.regular)
                                        .tint(AppColors.accent)
                                    }
                                }

                                if quoteViewModel.userQuotes.isEmpty {
                                    EmptyQuoteCard(style: .surface)
                                } else {
                                    Group {
                                        if showsQuotesGrid {
                                            LazyVGrid(
                                                columns: [GridItem(.adaptive(minimum: 280), spacing: 14, alignment: .top)],
                                                alignment: .leading,
                                                spacing: 14
                                            ) {
                                                ForEach(quoteViewModel.userQuotes, id: \.id) { quote in
                                                    LibraryQuoteHighlightCard(quote: quote)
                                                }
                                            }
                                        } else {
                                            ScrollView(.horizontal, showsIndicators: false) {
                                                LazyHStack(alignment: .top, spacing: 14) {
                                                    ForEach(quoteViewModel.userQuotes, id: \.id) { quote in
                                                        LibraryQuoteHighlightCard(quote: quote)
                                                            .containerRelativeFrame(.horizontal) { width, _ in
                                                                max(0, width - 28)
                                                            }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                    .transaction { transaction in
                                        transaction.animation = nil
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 12)
                    }
                }
            }
            .libraryData()
        }
    }
}

extension View {
    func libraryData() -> some View {
        modifier(LibraryDataModifier())
    }
}

private struct LibraryDataModifier: ViewModifier {
    @Environment(AuthViewModel.self) private var auth
    @Environment(LibraryViewModel.self) private var library
    @Environment(QuoteViewModel.self) private var quotes
    @State private var failed = false

    func body(content: Content) -> some View {
        content
            .task(id: auth.currentUser?.id) { await load(force: false) }
            .refreshable { await load(force: true) }
            .safeAreaInset(edge: .bottom) {
                if failed {
                    HStack {
                        Text("library_refresh_error").font(.subheadline)
                        Spacer()
                        Button("common_retry") { Task { await load(force: true) } }
                    }
                    .padding()
                    .background(.regularMaterial)
                }
            }
    }

    private func load(force: Bool) async {
        guard let id = auth.currentUser?.id else { return }
        failed = false
        do {
            async let books: Void = force
                ? library.refreshUserBooks(userId: id)
                : library.getUserBooks(userId: id)
            async let citations: Void = quotes.getAllQuotes(userId: id, force: force)
            _ = try await (books, citations)
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }
}
