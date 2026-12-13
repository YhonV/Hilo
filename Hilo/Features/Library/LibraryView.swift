import SwiftUI

struct LibraryView: View {
    @Environment(QuoteViewModel.self) private var quotes
    @Environment(LibraryViewModel.self) private var library
    @Environment(AuthViewModel.self) private var auth
    @State private var layout = LibraryLayout.grid
    @State private var order = LibraryOrder.recent

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    NavigationLink {
                        SavedQuotesView()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "quote.opening")
                                .foregroundStyle(AppColors.accent)
                                .accessibilityHidden(true)
                            Text("library_quotes")
                                .font(.body.weight(.medium))
                            Spacer(minLength: 0)
                            Text(quotes.userQuotes.count.formatted())
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                        }
                        .frame(minHeight: 54)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Divider()

                    if library.userBooks.isEmpty, let id = auth.currentUser?.id,
                       !library.hasLoadedBooks(for: id) {
                        if !library.loadFailed {
                            ProgressView().frame(maxWidth: .infinity, minHeight: 140)
                        }
                    } else {
                        LibraryBooksSectionView(books: library.userBooks, layout: layout, order: order)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .background(AppColors.background)
            .navigationTitle("library_text_tab")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        LibraryLayoutPicker(layout: $layout)
                        Picker("library_sort", selection: $order) {
                            Label("library_recent", systemImage: "clock").tag(LibraryOrder.recent)
                            Label("library_by_title", systemImage: "book").tag(LibraryOrder.title)
                            Label("library_by_author", systemImage: "person").tag(LibraryOrder.author)
                        }
                        .pickerStyle(.inline)
                    } label: {
                        Label("library_options", systemImage: "ellipsis")
                    }
                }
            }
            .libraryData()
        }
    }
}

struct LibraryLayoutPicker: View {
    @Binding var layout: LibraryLayout

    var body: some View {
        Picker("library_view", selection: $layout) {
            Label("library_grid", systemImage: "square.grid.2x2").tag(LibraryLayout.grid)
            Label("library_list", systemImage: "list.bullet").tag(LibraryLayout.list)
            Label("library_carousel", systemImage: "rectangle.portrait.on.rectangle.portrait")
                .tag(LibraryLayout.carousel)
        }
        .pickerStyle(.inline)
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
