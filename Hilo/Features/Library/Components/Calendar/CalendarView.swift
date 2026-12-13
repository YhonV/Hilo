

import SwiftUI

struct CalendarView: View {

    @ObservedObject var viewModel: CalendarViewModel
    @Environment(LibraryViewModel.self) private var library
    @Environment(QuoteViewModel.self) private var quotes
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var selectedDay: SelectedCalendarDay?

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: 4),
        count: 7
    )

    private var weekDays: [String] {

        let calendar = Calendar.autoupdatingCurrent
        let symbols = calendar.veryShortStandaloneWeekdaySymbols

        return (0..<7).map { offset in
            let index = (calendar.firstWeekday - 1 + offset) % 7
            return symbols[index]
        }
    }

    var body: some View {

        VStack(alignment: .leading, spacing: 12) {

            calendarHeader

            if viewModel.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical)
            } else if let errorMessage = viewModel.errorMessage {
                VStack(spacing: 12) {
                    Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button(String(localized: "common_retry")) {
                        Task { await viewModel.reloadCurrentPeriod() }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical)
            } else {
                weekDaysHeader
                calendarGrid
            }
        }
        .animation(
            .smooth(duration: 0.35),
            value: viewModel.isExpanded
        )
        .task(id: [library.readingRevision, quotes.revision]) {
            await viewModel.reloadCurrentPeriod()
        }
        .sheet(item: $selectedDay) { day in

            CalendarDayDetailSheet(
                date: day.date,
                activities: viewModel.activities(on: day.date)
            )
            .presentationDragIndicator(.visible)
            .presentationDetents([
                .height(320),
                .large
            ])
        }
    }

    // MARK: - Encabezado

    private var calendarHeader: some View {

        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            VStack(alignment: .leading, spacing: 4) {
                Text("home_activity")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text(viewModel.monthTitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 0) {
                Button {
                    Task { await viewModel.navigate(by: -1) }
                } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                }
                .accessibilityLabel("home_calendar_previous")

                Button {
                    Task { await viewModel.navigate(by: 1) }
                } label: {
                    Image(systemName: "chevron.right").frame(width: 44, height: 44)
                }
                .accessibilityLabel("home_calendar_next")

                Button {
                    Task { await viewModel.toggleExpanded() }
                } label: {
                    Image(systemName: viewModel.isExpanded ? "chevron.up" : "chevron.down")
                        .frame(width: 44, height: 44)
                        .contentTransition(.symbolEffect(.replace))
                }
                .accessibilityLabel(viewModel.isExpanded
                    ? String(localized: "calendar_collapse") : String(localized: "calendar_expand"))
            }
            .buttonStyle(.plain)
            .foregroundStyle(AppColors.accent)
            .disabled(viewModel.isLoading)
        }
        .sensoryFeedback(.selection, trigger: viewModel.isExpanded)
    }

    // MARK: - Encabezado de semana

    private var weekDaysHeader: some View {

        LazyVGrid(
            columns: columns,
            spacing: 6
        ) {

            ForEach(0..<7, id: \.self) { index in

                Text(weekDays[index])
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - Calendario

    private var calendarGrid: some View {

        LazyVGrid(
            columns: columns,
            spacing: 8
        ) {

            ForEach(
                Array(viewModel.visibleDays.enumerated()),
                id: \.offset
            ) { item in

                if let date = item.element {

                    CalendarDayCell(
                        date: date,
                        books: viewModel.books(on: date),
                        activityCount: viewModel.activities(on: date).count,
                        showsCovers: !viewModel.activities.isEmpty
                    ) {
                        selectedDay = SelectedCalendarDay(date: date)
                    }

                } else {

                    Color.clear
                        .frame(height: viewModel.activities.isEmpty ? 44 : 66)
                }
            }
        }
    }
}

// MARK: - Día seleccionado

private struct SelectedCalendarDay: Identifiable {

    let date: Date

    var id: Date {
        date
    }
}
