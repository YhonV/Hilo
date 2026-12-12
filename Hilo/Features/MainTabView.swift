//
//  MainTabView.swift
//  Hilo
//
//  Created by Yhon Vivas on 03-03-26.
//

import SwiftUI

struct MainTabView: View {
    @Environment(AuthViewModel.self) private var authViewModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab = 0;
    @State private var quoteViewModel = QuoteViewModel()
    @State private var libraryViewModel = LibraryViewModel()
    
    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("home_text_tab", systemImage: "house.fill", value: 0) {
                HomeView()
            }
            Tab("search_text_tab", systemImage: "magnifyingglass", value: 1, role: .search) {
                SearchView()
            }
            Tab("library_text_tab", systemImage: "books.vertical.fill", value: 2) {
                LibraryView()
            }
            Tab("profile_text_tab", systemImage: "person.fill", value: 3) {
                ProfileView()
            }
        }
        .tint(AppColors.accent)
        .onChange(of: selectedTab) { AppHaptics.selection() }
        .environment(quoteViewModel)
        .environment(libraryViewModel)
        .task(id: authViewModel.currentUser?.id) {
            guard authViewModel.currentUser != nil else { return }
            await refreshReminderProgress()
        }
        .onChange(of: libraryViewModel.revision) {
            syncReminders()
        }
        .onChange(of: libraryViewModel.readingRevision) {
            Task { await refreshReminderProgress(afterWrite: true) }
        }
        .onChange(of: libraryViewModel.lastReadingAction) {
            if let id = authViewModel.currentUser?.id, let date = libraryViewModel.lastReadingAction {
                ReadingReminderService.shared.recordActivity(userID: id, at: date)
            }
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                ReadingReminderService.shared.reconcile()
                WeeklyGoalReminderService.shared.reconcile()
                Task { await refreshReminderProgress() }
            }
        }
    }

    private func refreshReminderProgress(afterWrite: Bool = false) async {
        let reminders = ReadingReminderService.shared
        let goal = WeeklyGoalReminderService.shared
        async let activity: Void = reminders.inactivityEnabled ? reminders.refreshActivity() : ()
        let needsWeekly = (goal.enabled || goal.showsOnHome) && (afterWrite || !goal.isLoading)
        async let weekly: Void = needsWeekly ? goal.refresh() : ()
        _ = await (activity, weekly)
    }

    private func syncReminders() {
        guard let id = authViewModel.currentUser?.id,
              libraryViewModel.hasLoadedBooks(for: id) else { return }
        ReadingReminderService.shared.updateLibrary(
            userID: id,
            hasActiveReading: libraryViewModel.userBooks.contains { $0.userId == id && $0.statusId == 1 }
        )
    }
}
