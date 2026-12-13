import SwiftUI

struct ProfileActivitySection: View {
    let today: Date
    @Environment(LibraryViewModel.self) private var library
    @State private var activity: ProfileActivity?
    @State private var failed = false
    @State private var retry = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            NavigationLink {
                ProfileCalendar()
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    ProfileSectionTitle(title: String(localized: "calendar_title"))
                    if let activity {
                        heatmap(activity)
                    } else if !failed {
                        ProgressView().frame(maxWidth: .infinity, minHeight: 100)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("profile.calendar")
            if failed {
                Text("calendar_load_error").font(.subheadline).foregroundStyle(.secondary)
                Button("common_retry") { retry += 1 }
            }
        }
        .task(id: "\(today.timeIntervalSince1970)-\(library.revision)-\(retry)") {
            var period = ProfileActivity(today: today)
            guard let start = period.weeks.first?.first else { return }
            failed = false
            do {
                let events = try await CalendarService.shared.getCalendarActivities(startDate: start, endDate: today)
                try Task.checkCancellation()
                period.record(events)
                activity = period
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
    }

    private func heatmap(_ period: ProfileActivity) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 4) {
                ForEach(period.weeks.indices, id: \.self) { index in
                    VStack(spacing: 4) {
                        ForEach(period.weeks[index], id: \.self) { day in
                            let count = period.counts[day, default: 0]
                            RoundedRectangle(cornerRadius: 3)
                                .fill(count > 0 ? AppColors.accent.opacity(min(1, 0.38 + Double(count) * 0.21))
                                      : Color.primary.opacity(0.07))
                                .frame(height: 12)
                                .overlay {
                                    if day == period.today {
                                        RoundedRectangle(cornerRadius: 3).strokeBorder(AppColors.accent, lineWidth: 1.5)
                                    }
                                }
                                .opacity(day > period.today ? 0 : 1)
                        }
                    }
                }
            }
            .accessibilityHidden(true)

            if let start = period.weeks.first?.first {
                let range = (start..<period.today).formatted(.interval.day().month(.abbreviated))
                let days = period.counts.count
                let count = days == 1 ? String(localized: "profile_one_day")
                    : String(format: String(localized: "profile_active_days"), days)
                ViewThatFits(in: .horizontal) {
                    HStack { Text(range); Spacer(); Text(count) }.fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading) { Text(range); Text(count) }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        }
    }
}

private struct ProfileCalendar: View {
    @StateObject private var calendar: CalendarViewModel = {
        let model = CalendarViewModel()
        model.isExpanded = true
        return model
    }()

    var body: some View {
        ScrollView {
            CalendarView(viewModel: calendar).padding(20)
        }
        .background(AppColors.background)
        .navigationTitle("calendar_title")
        .navigationBarTitleDisplayMode(.inline)
    }
}
