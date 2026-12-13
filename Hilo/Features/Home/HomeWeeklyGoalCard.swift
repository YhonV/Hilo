import SwiftUI

struct HomeWeeklyGoalCard: View {
    @State private var goal = WeeklyGoalReminderService.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var progress: WeeklyReadingGoal? {
        guard let progress = goal.progress,
              progress.weekStart == WeeklyReadingGoal.start(of: Date()) else { return nil }
        return progress
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            NavigationLink {
                ReadingRemindersView()
            } label: {
                VStack(alignment: .leading, spacing: 10) {
                    let layout = dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                        : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
                    layout {
                        HStack(spacing: 5) {
                            Text("weekly_goal_title")
                                .font(.headline)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                        }
                        if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
                        if let progress {
                            Text(String(format: String(localized: "weekly_goal_count"),
                                        progress.pagesRead, progress.targetPages))
                                .font(.subheadline.weight(.medium))
                                .monospacedDigit()
                                .foregroundStyle(AppColors.accent)
                        } else if goal.isLoading {
                            ProgressView().accessibilityLabel("home_goal_loading")
                        } else {
                            Text(String(format: String(localized: "weekly_goal_target"), goal.targetPages))
                                .font(.subheadline)
                        }
                    }
                    if let progress {
                        ProgressView(value: progress.fraction)
                            .tint(AppColors.accent)
                            .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: progress.fraction)
                            .accessibilityHidden(true)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(weekLabel)
                        if progress?.isComplete == true {
                            Label("home_goal_success", systemImage: "checkmark")
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    if goal.enabled {
                        Label(reminderStatus, systemImage: "bell")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("home_goal_manage"))

            if progress == nil && !goal.isLoading {
                Text("home_goal_unavailable")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button("common_retry") { Task { await goal.refresh() } }
                    .tint(AppColors.accent)
                    .frame(minHeight: 44)
            } else if let error = goal.errorMessage, !goal.isLoading {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .task {
            if progress == nil && !goal.isLoading { await goal.refresh() }
        }
    }

    private var weekLabel: String {
        let start = WeeklyReadingGoal.start(of: Date())
        let end = WeeklyReadingGoal.calendar.date(byAdding: .day, value: 6, to: start)!
        return (start..<end).formatted(.interval.day().month(.abbreviated))
    }

    private var reminderStatus: String {
        if !goal.permissionGranted { return String(localized: "home_goal_permission") }
        if goal.isLoading { return String(localized: "home_goal_loading") }
        if goal.errorMessage != nil { return String(localized: "home_goal_reminder_review") }
        if progress?.isComplete == true { return String(localized: "home_goal_reminder_done") }
        if let next = goal.scheduledDates.first(where: { $0 > Date() }) {
            return next.formatted(.dateTime.weekday(.wide).hour().minute())
        }
        return String(localized: "weekly_goal_no_pending")
    }
}
