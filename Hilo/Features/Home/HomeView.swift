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
    @StateObject private var calendar = CalendarViewModel()
    @State private var weeklyGoal = WeeklyGoalReminderService.shared
    @State private var isLoadingBooks = false
    @State private var booksLoadFailed = false
    @State private var loadedBooksForUser: UUID?

    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
//                        Text(String(localized: "home_text_tab"))
//                            .font(.headline)
//                            .frame(minHeight: 44, alignment: .leading)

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
                        if !libraryViewModel.userBooks.isEmpty || (!isLoadingBooks && !booksLoadFailed) {
                            HomeReadingSection(books: libraryViewModel.userBooks)
                        }

                        if weeklyGoal.showsOnHome {
                            HomeWeeklyGoalCard()
                                .padding(.top, 8)
                        }

                        CalendarView(viewModel: calendar)
                            .padding(.top, 8)

                        if let userID = authViewModel.currentUser?.id,
                           loadedBooksForUser == userID {
                            HomeDiscoverySection(userID: userID, books: libraryViewModel.userBooks)
                                .padding(.top, 8)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 20)
                }
            }
            .refreshable {
                async let books: Void = loadBooks(force: true)
                async let period: Void = calendar.reloadCurrentPeriod()
                let needsWeekly = weeklyGoal.showsOnHome || weeklyGoal.enabled
                async let weekly: Void = needsWeekly ? weeklyGoal.refresh() : ()
                _ = await (books, period, weekly)
            }
            .task(id: authViewModel.currentUser?.id) {
                await loadBooks()
            }
        }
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
