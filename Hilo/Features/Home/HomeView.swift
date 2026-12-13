//
//  HomeView.swift
//  Hilo
//
//  Created by Yhon Vivas on 24-02-26.
//
import SwiftUI

struct HomeView: View {
    @Environment(AuthViewModel.self) private var authViewModel
    @Environment(LibraryViewModel.self) private var libraryViewModel
    @Environment(QuoteViewModel.self) private var quoteViewModel
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var calendar = CalendarViewModel()
    @State private var weeklyGoal = WeeklyGoalReminderService.shared
    @State private var isLoadingBooks = false
    @State private var booksLoadFailed = false
    @State private var loadedBooksForUser: UUID?
    @State private var memoryWindows = ReadingMemory.windows()
    @State private var memories: (request: MemoryRequest, quotes: [MemoryQuote])?
    @State private var memoryLoadID = UUID()

    private struct MemoryRequest: Equatable {
        let userID: UUID
        let windows: [ReadingMemory.Window]
        let revision: Int
    }

    private var memoryRequest: MemoryRequest? {
        guard let userID = authViewModel.currentUser?.id, loadedBooksForUser == userID,
              !libraryViewModel.userBooks.isEmpty else { return nil }
        return MemoryRequest(userID: userID, windows: memoryWindows, revision: quoteViewModel.revision)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        if isLoadingBooks && libraryViewModel.userBooks.isEmpty {
                            ProgressView()
                                .frame(maxWidth: .infinity, minHeight: 180)
                        } else if booksLoadFailed {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(String(localized: "books_load_error_title"))
                                    .font(.subheadline)
                                Button(String(localized: "common_retry")) {
                                    Task { await loadBooks(force: true) }
                                }
                                .tint(AppColors.accent)
                            }
                        }
                        let reading = libraryViewModel.userBooks.filter { $0.statusId == BookStatus.reading.id }
                        if !reading.isEmpty {
                            HomeReadingSection(books: reading)
                            Divider()
                        }

                        if let memoryCard {
                            memoryCard.id(memoryCard.memory.quote.id)
                            Divider()
                        }

                        if reading.isEmpty { discovery }

                        VStack(alignment: .leading, spacing: 14) {
                            CalendarView(viewModel: calendar)
                            if weeklyGoal.showsOnHome {
                                HomeWeeklyGoalCard()
                            }
                        }

                        if !reading.isEmpty { discovery }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("home_text_tab")
            .refreshable {
                async let books: Void = loadBooks(force: true)
                async let quotes: Void = loadMemories(force: true)
                async let period: Void = calendar.reloadCurrentPeriod()
                let needsWeekly = weeklyGoal.showsOnHome || weeklyGoal.enabled
                async let weekly: Void = needsWeekly ? weeklyGoal.refresh() : ()
                _ = await (books, quotes, period, weekly)
            }
            .onChange(of: scenePhase, initial: true) {
                if scenePhase == .active { memoryWindows = ReadingMemory.windows() }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                memoryWindows = ReadingMemory.windows()
            }
            .task(id: memoryRequest) { await loadMemories() }
            .task(id: authViewModel.currentUser?.id) {
                await loadBooks()
            }
        }
    }

    @ViewBuilder
    private var discovery: some View {
        if let userID = authViewModel.currentUser?.id, loadedBooksForUser == userID {
            HomeDiscoverySection(userID: userID, books: libraryViewModel.userBooks)
        }
    }

    private var memoryCard: HomeMemoryCard? {
        if let memories, memories.request == memoryRequest, !memories.quotes.isEmpty {
            let books = libraryViewModel.userBooks.filter { $0.userId == memories.request.userID }
            if let memory = ReadingMemory.select(
                from: memories.quotes, windows: memoryWindows, activeBooks: Set(books.map(\.userBookId))
            ), let book = books.first(where: { $0.userBookId == memory.quote.userBookId }) {
                return HomeMemoryCard(memory: memory, book: book)
            }
        }
        #if DEBUG
        if let example = ReadingMemory.example(in: memoryWindows) {
            return HomeMemoryCard(memory: example, book: .memoryExample, isExample: true)
        }
        #endif
        return nil
    }

    private func loadMemories(force: Bool = false) async {
        guard let request = memoryRequest else {
            memories = nil
            return
        }
        guard force || memories?.request != request else { return }
        let loadID = UUID()
        memoryLoadID = loadID
        let quotes = try? await QuoteService.shared.memoryQuotes(userId: request.userID, windows: request.windows)
        guard !Task.isCancelled, memoryLoadID == loadID, memoryRequest == request else { return }
        memories = quotes.map { (request, $0) }
    }

    private func loadBooks(force: Bool = false) async {
        guard let userID = authViewModel.currentUser?.id else { return }
        isLoadingBooks = true
        booksLoadFailed = false
        defer { isLoadingBooks = false }
        do {
            if force {
                try await libraryViewModel.refreshUserBooks(userId: userID)
            } else {
                try await libraryViewModel.getUserBooks(userId: userID)
            }
            guard !Task.isCancelled, authViewModel.currentUser?.id == userID else { return }
            loadedBooksForUser = userID
        } catch {
            guard !Task.isCancelled else { return }
            booksLoadFailed = true
        }
    }
}


#Preview {
    HomeView()
        .environment(AuthViewModel())
        .environment(LibraryViewModel())
        .environment(QuoteViewModel())
}
