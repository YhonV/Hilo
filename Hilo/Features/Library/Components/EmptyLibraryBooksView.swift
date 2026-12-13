import SwiftUI

struct EmptyLibraryBooksView: View {
    let status: BookStatus?

    private var message: (title: LocalizedStringKey, detail: LocalizedStringKey) {
        switch status {
        case nil: ("library_empty_title", "library_empty_detail")
        case .reading: ("library_empty_reading_title", "library_empty_reading_description")
        case .toRead: ("library_empty_to_read_title", "library_empty_to_read_description")
        case .read: ("library_empty_read_title", "library_empty_read_description")
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            Text(message.title).font(.system(.title3, design: .serif, weight: .medium))
            Text(message.detail).font(.subheadline).foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 42)
    }
}
