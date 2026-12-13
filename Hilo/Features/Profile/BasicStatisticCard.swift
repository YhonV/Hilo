import SwiftUI

struct ProfileStatsLink: View {
    let summary: ProfileReadingSummary
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationLink {
            ProfileStatistics(summary: summary)
        } label: {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 12))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 6))
            HStack {
                layout {
                    metric(summary.history.count, "books_read")
                    metric(summary.pagesRead, "profile_pages")
                    metric(summary.readingCount, "reading")
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("profile_stats")
        .accessibilityIdentifier("profile.stats")
    }

    private func metric(_ value: Int, _ name: LocalizedStringKey) -> some View {
        VStack(spacing: 3) {
            Text(value, format: .number)
                .font(.title.bold()).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.65)
            Text(name).font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct ProfileStatistics: View {
    let summary: ProfileReadingSummary

    var body: some View {
        List {
            Section {
                row("books_read", summary.history.count)
                row("reading", summary.readingCount)
                row("to_read", summary.toReadCount)
            }
            Section {
                row("pages_read", summary.pagesRead)
                row("pages_remaining", summary.pagesRemaining)
                row("finished_this_year", summary.thisYear.count)
            }
            NavigationLink("profile_history") { ProfileHistory(summary: summary) }
        }
        .scrollContentBackground(.hidden)
        .background(AppColors.background)
        .navigationTitle("profile_stats")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ name: LocalizedStringKey, _ value: Int) -> some View {
        LabeledContent(name) { Text(value, format: .number).monospacedDigit() }
    }
}
