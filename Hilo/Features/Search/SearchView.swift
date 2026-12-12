//
//  SearchView.swift
//  Hilo
//
//  Created by Yhon Vivas on 24-02-26.
//
import SwiftUI

struct SearchView: View {
    @State private var searchViewModel = SearchViewModel()
    @State private var showScrollToTop = false
    @State private var selectedGenre: BookGenre?
    
    private var bestMatches: [Book] {
        Array(searchViewModel.books.prefix(3))
    }

    private var otherResults: [Book] {
        Array(searchViewModel.books.dropFirst(3))
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background
                    .ignoresSafeArea()
                
                ScrollViewReader { proxy in
                    ScrollView {
                        Color.clear
                            .frame(height: 0)
                            .id("top")
                        
                        
                        if searchViewModel.searchText
                            .trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {

                            if !searchViewModel.recentSearches.isEmpty {
                                RecentSearchesView(
                                    searches: searchViewModel.recentSearches,
                                    onSearchSelected: { query in
                                        searchViewModel.searchText = query
                                    },
                                    onClearHistory: {
                                        searchViewModel.clearRecentSearches()
                                    }
                                )
                            }
                            
                            
                            if !searchViewModel.discoveryBooks.isEmpty {
                                DiscoveryBooksSectionView(
                                    books: searchViewModel.discoveryBooks,
                                    isLoading: searchViewModel.discoveryIsLoading,
                                    onRefresh: {
                                        Task {
                                            await searchViewModel.loadDiscoveryBooks(
                                                forceRefresh: true
                                            )
                                        }
                                    }
                                )
                                .padding(.top, 24)

                            } else if searchViewModel.discoveryIsLoading {
                                RecommendedBooksSkeletonView(
                                    title: String(localized: "search_discover_books")
                                )
                                .padding(.top, 24)
                            }
                            
                            ExploreGenresView { genre in
                                selectedGenre = genre
                            }
                            .padding(.top, 24)
                            .padding(.bottom, 32)
                            .navigationDestination(item: $selectedGenre) { genre in
                                GenreBooksView(genre: genre)
                            }
                            .padding(.top, 24)
                            .padding(.bottom, 32)

                        } else if searchViewModel.isSearching {
                            SearchResultsSkeletonView()
                            AdditionalSearchResultsSkeletonView()
                                    .padding(.horizontal)
                                    .padding(.top, 24)
                            RecommendedBooksSkeletonView(
                                title: String(localized: "search_same_author")
                            )

                        } else if let error = searchViewModel.searchError {
                            VStack(spacing: 12) {
                                Text(error)
                                    .foregroundStyle(.secondary)
                                Button(String(localized: "common_retry")) {
                                    Task { await searchViewModel.searchBooks() }
                                }
                            }
                            .padding()
                        } else if !searchViewModel.books.isEmpty {

                            HStack(spacing: 8) {
                                Image(systemName: "book.closed")
                                    .foregroundStyle(AppColors.primaryStrong)
                                Text("search_best_matches")
                                    .font(.headline)
                                Spacer()
                                Text(String(format: String(localized: "search_top_count"), bestMatches.count))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal)
                            .padding(.bottom, 12)

                        
                            LazyVStack(spacing: 0) {
                                ForEach(bestMatches, id: \.externalId) { book in
                                    NavigationLink {
                                        BookDetailView(book: book)
                                    } label: {
                                        BookSearchResultRow(book: book)
                                    }
                                    .buttonStyle(.plain)
                                    
                                    Divider()
                                }
                            }
                            .padding(.horizontal)
                            
                            if !otherResults.isEmpty {
                                AdditionalSearchResultsView(books: otherResults, model: searchViewModel)
                                    .padding(.horizontal)
                                    .padding(.top, 24)
                            }
                            
                            if searchViewModel.recommendationsIsLoading {
                                RecommendedBooksSkeletonView(
                                    title: String(localized: "search_same_author")
                                )

                            } else if !searchViewModel.recommendedBooks.isEmpty {
                                RecommendedBooksSectionView(
                                    books: searchViewModel.recommendedBooks,
                                    title: String(localized: "search_same_author")
                                )
                                .padding(.top, 24)
                            }
                        } else if searchViewModel.hasSearched &&
                                searchViewModel.books.isEmpty {

                            EmptySearchResultsView(
                                searchText: searchViewModel.searchText
                            )
                        }
                    }
                    .onScrollGeometryChange(for: Bool.self) { geometry in
                        geometry.contentOffset.y > 300
                    } action: { _, isScrolled in
                        showScrollToTop = isScrolled
                    }
                    .overlay(alignment: .bottomTrailing) {
                        if showScrollToTop {
                            Button {
                                withAnimation(.smooth) {
                                    proxy.scrollTo("top", anchor: .top)
                                }
                            } label: {
                                Image(systemName: "arrow.up")
                                    .font(.headline)
                                    .foregroundStyle(AppColors.primaryStrong)
                                    .frame(width: 48, height: 48)
                                    .glassEffect(.regular.interactive(), in: .circle)
                            }
                            .padding(.trailing, 20)
                            .padding(.bottom, 20)
                            .transition(.opacity)
                        }
                    }
                }
                .searchable(
                    text: $searchViewModel.searchText,
                    placement: .navigationBarDrawer(displayMode: .always)
                )
                .task(id: searchViewModel.searchText) {

                    let query = searchViewModel.searchText.trimmingCharacters(in: .whitespacesAndNewlines)

                    if query.count < 2 {
                        searchViewModel.restoreInitialBooks()
                        return
                    }


                    do {
                        try await Task.sleep(for: .milliseconds(400))

                        try Task.checkCancellation()

                        await searchViewModel.searchBooks()
                    } catch is CancellationError {
                        // El usuario siguió escribiendo
                    } catch {
                        print("Error debounce búsqueda:", error)
                    }
                }

            }
        }
        .task {
            searchViewModel.loadRecentSearches()
            await searchViewModel.loadDiscoveryBooks()
        }
    }
}
