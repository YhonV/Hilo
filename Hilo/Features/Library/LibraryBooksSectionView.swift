import SwiftUI

struct LibraryBooksSectionView: View {
    let books: [UserLibraryBook]
    let layout: LibraryLayout
    let order: LibraryOrder
    @State private var status: BookStatus?

    var body: some View {
        let filtered = order.books(in: books, status: status)
        VStack(alignment: .leading, spacing: 18) {
            if !books.isEmpty {
                ViewThatFits(in: .horizontal) {
                    filters
                    Picker("reading_status_title", selection: $status) {
                        Text("library_all").tag(BookStatus?.none)
                        Text("reading").tag(BookStatus.reading)
                        Text("to_read").tag(BookStatus.toRead)
                        Text("books_read").tag(BookStatus.read)
                    }
                    .pickerStyle(.menu)
                    .frame(minHeight: 44)
                }
                .padding(.top, 6)
            }

            if filtered.isEmpty {
                EmptyLibraryBooksView(status: books.isEmpty ? nil : status)
            } else {
                switch layout {
                case .grid:
                    LibraryBooksGridView(books: filtered)
                case .list:
                    LazyVStack(spacing: 14) {
                        ForEach(filtered, id: \.userBookId) { book in
                            LibraryBookRow(book: book)
                            if book.userBookId != filtered.last?.userBookId { Divider() }
                        }
                    }
                case .carousel:
                    LibraryBooksCarouselView(userLibraryBooks: filtered)
                }
            }
        }
        .onChange(of: books.isEmpty) {
            if books.isEmpty { status = nil }
        }
        .onChange(of: status) { AppHaptics.selection() }
    }

    private var filters: some View {
        HStack(spacing: 0) {
            filter(nil, "library_all")
            Spacer(minLength: 16)
            filter(.reading, "reading")
            Spacer(minLength: 16)
            filter(.toRead, "to_read")
            Spacer(minLength: 16)
            filter(.read, "books_read")
        }
    }

    private func filter(_ option: BookStatus?, _ title: LocalizedStringKey) -> some View {
        let selected = status == option
        return Button {
            guard !selected else { return }
            status = option
        } label: {
            Text(title)
                .font(.subheadline.weight(selected ? .semibold : .medium))
                .foregroundStyle(selected ? AppColors.accent : Color.secondary)
                .fixedSize(horizontal: true, vertical: false)
                .frame(minWidth: 44, minHeight: 44)
                .overlay(alignment: .bottom) {
                    if selected { Capsule().fill(AppColors.accent).frame(height: 2.5) }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
