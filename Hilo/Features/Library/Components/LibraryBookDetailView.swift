//
//  LibraryBookDetailView.swift
//  Hilo
//
//  Created by Cactu on 19-09-26.
//

import SwiftUI
import Nuke

struct LibraryBookDetailView: View {
    let bookDetail: UserLibraryBook
    @State private var coverImage: UIImage?
    @State private var isLoadingCover = false
    @State private var isLoadingQuotes = false
    @State private var quotesError: String?

    private var bookQuotes: [Quote] {
        quoteViewModel.quotes.filter { $0.userBookId == currentBook.userBookId }
    }
    @State private var showReadingStatusOptions: Bool = false
    @State private var showQuoteSheet: Bool = false
    
    @Environment(LibraryViewModel.self) private var libraryViewModel
    @Environment(QuoteViewModel.self) private var quoteViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var showRemoveConfirmation = false
    @State private var isRemovingBook = false
    @State private var removeError: String?

    init(bookDetail: UserLibraryBook) {
        self.bookDetail = bookDetail
        let cachedImage = BookCoverSource.cachedImage(bookDetail.edition.coverUrl)
        _coverImage = State(initialValue: cachedImage)
    }
    
    private var currentBook: UserLibraryBook {
        libraryViewModel.userBooks.first {
            $0.userBookId == bookDetail.userBookId
        } ?? bookDetail
    }
    
    private var progress: Double {
        guard let currentPage = currentBook.currentPage,
              let totalPages = currentBook.edition.numberOfPages,
              totalPages > 0 else {
            return 0
        }

        let value = Double(currentPage) / Double(totalPages)

        return min(max(value, 0), 1)
    }

    private var progressPercentage: Int {Int(progress * 100)}
    
    var body: some View {
        ZStack {
            ImageGradient(image: coverImage).ignoresSafeArea()
            ScrollView {
                // MARK: - Portada, titulo, progreso del libro
                coverTitleAndBookProgres
                
                // MARK: - Acciones - Acción principal según estado
                VStack {
                    Button {
                        showReadingStatusOptions = true
                        AppHaptics.action()
                    } label: {
                        Group {
                                if currentBook.status.name == "read" {
                                    Label(String(localized: "reading_reread"), systemImage: "arrow.counterclockwise")
                                } else if currentBook.status.name == "toRead" {
                                    Label(String(localized: "reading_start_reading"), systemImage: "book")
                                } else {
                                    Label(String(localized: "reading_update_progress"), systemImage: "book.pages")
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .buttonStyle(.glassProminent)
                    .tint(AppColors.accent)
                    .foregroundStyle(.white)
                    .fontWeight(.semibold)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 5)
                    .sheet(isPresented: $showReadingStatusOptions) {
                        ReadingActionSheetView(bookDetail: currentBook)
                            .presentationDetents([
                                .height(readingSheetHeight)
                            ])
                            .presentationDragIndicator(.visible)
                    }
                }
                
                VStack {
                    HStack(spacing: 12) {
                        
                        // Agregar cita
                        Button {
                            AppHaptics.action()
                            showQuoteSheet.toggle()
                        } label: {
                            Label(String(localized: "quote_add"), systemImage: "quote.bubble")
                                .font(.subheadline)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                        }
                        .buttonStyle(.glassProminent)
                        .tint(.white)
                        .foregroundStyle(.black)
                        .fontWeight(.semibold)
                        .sheet(isPresented: $showQuoteSheet) {
                            QuotesSheetView(bookDetail: currentBook, userBookId: currentBook.userBookId)
                                .presentationDetents([.height(250), .medium, .large])
                                .presentationDragIndicator(.visible)
                        }
                    }
                    .padding(.horizontal, 20)
                }
                
                // MARK: - Citas asociadas al libro
                
                VStack(alignment: .leading, spacing: 12) {
                    Text(String(localized: "quotes_yours"))
                        .font(.title2.bold())
                        .foregroundStyle(.white)

                    if isLoadingQuotes && bookQuotes.isEmpty {
                        ProgressView().tint(.white)
                    } else if let quotesError {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(quotesError).foregroundStyle(.white)
                            Button(String(localized: "common_retry")) {
                                Task { await getQuotes() }
                            }
                        }
                    } else if bookQuotes.isEmpty {
                        EmptyQuoteCard(style: .overlay)
                            .frame(maxWidth: .infinity)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(alignment: .top, spacing: 12) {
                                ForEach(bookQuotes, id: \.id) { quote in
                                    QuoteCardView(
                                        quote: quote,
                                        totalPages: currentBook.edition.numberOfPages,
                                        bookTitle: currentBook.book.title,
                                        bookCoverURL: currentBook.edition.coverUrl
                                    )
                                    .containerRelativeFrame(.horizontal) { width, _ in max(0, width - 16) }
                                }
                            }
                        }

                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                
                // MARK: - Detalles del libro
                VStack(alignment: .leading, spacing: 16) {
                    Text(String(localized: "book_details"))
                        .font(.title2.bold())
                        .foregroundStyle(.white)

                    VStack(spacing: 0) {

                        if let publisher = currentBook.edition.publisher,
                           !publisher.isEmpty {
                            BookDetailRow(
                                title: String(localized: "book_publisher"),
                                value: publisher,
                                systemImage: "building.2"
                            )
                        }

                        if let publishedDate = currentBook.edition.publishedDate,
                           !publishedDate.isEmpty {
                            BookDetailRow(
                                title: String(localized: "book_publication_date"),
                                value: publishedDate,
                                systemImage: "calendar"
                            )
                        }

                        if let numberOfPages = currentBook.edition.numberOfPages {
                            BookDetailRow(
                                title: String(localized: "book_pages"),
                                value: "\(numberOfPages)",
                                systemImage: "book.pages"
                            )
                        }

                        if let isbn = currentBook.edition.isbn,
                           !isbn.isEmpty {
                            BookDetailRow(
                                title: String(localized: "book_isbn"),
                                value: isbn,
                                systemImage: "barcode"
                            )
                        }
                    }
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
            }
            .task(id: currentBook.edition.coverUrl) {
                await getCoverImage()
            }
            .task(id: currentBook.userBookId) {
                await getQuotes()
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        AppHaptics.warning()
                        showRemoveConfirmation = true
                    } label: {
                        Image(systemName: "trash")
                    }
                    .accessibilityLabel(String(localized: "library_remove_book"))
                    .disabled(isRemovingBook)
                }
            }
            .alert(
                String(localized: "library_remove_confirmation"),
                isPresented: $showRemoveConfirmation
            ) {
                Button(String(localized: "common_cancel"), role: .cancel) {}

                Button(String(localized: "library_remove_book"), role: .destructive) {
                    Task {
                        await removeBook()
                    }
                }
            } message: {
                Text(String(localized: "library_remove_description"))
            }
            .alert(
                String(localized: "library_remove_error"),
                isPresented: Binding(
                    get: { removeError != nil },
                    set: { if !$0 { removeError = nil } }
                )
            ) {
                Button(String(localized: "common_ok"), role: .cancel) {
                    removeError = nil
                }
            } message: {
                Text(removeError ?? "")
            }
        }
    }
    
    private func getQuotes() async {
        guard !isLoadingQuotes else { return }
        isLoadingQuotes = true
        quotesError = nil
        defer { isLoadingQuotes = false }
        do {
            try await quoteViewModel.getQuotes(userBookId: currentBook.userBookId)
        } catch {
            guard !Task.isCancelled else { return }
            quotesError = String(localized: "quotes_load_error")
        }
    }
    
    private func getCoverImage() async {
        let source = currentBook.edition.coverUrl
        coverImage = BookCoverSource.cachedImage(source)
        isLoadingCover = false
        guard let source, !source.isEmpty else { return }
        isLoadingCover = true
        defer { if !Task.isCancelled { isLoadingCover = false } }
        if coverImage == nil {
            let thumbnail = try? await ImagePipeline.shared.image(for: BookCoverSource.request(source))
            guard !Task.isCancelled else { return }
            coverImage = thumbnail
        }
        if let detail = try? await ImagePipeline.shared.image(for: BookCoverSource.request(source, detail: true)),
           !Task.isCancelled { coverImage = detail }
    }

    private func formatDate(_ dateString: String) -> String {
        let inputFormatter = DateFormatter()
        inputFormatter.locale = Locale(identifier: "en_US_POSIX")
        inputFormatter.calendar = Calendar(identifier: .gregorian)
        inputFormatter.dateFormat = "yyyy-MM-dd"

        let outputFormatter = DateFormatter()
        outputFormatter.locale = .autoupdatingCurrent
        outputFormatter.setLocalizedDateFormatFromTemplate("d MMM yyyy")

        guard let date = inputFormatter.date(from: dateString) else {
            return dateString
        }

        return outputFormatter.string(from: date)
    }
    
    private var readingSheetHeight: CGFloat {
        switch currentBook.status.name {
        case "reading":
            return 380

        case "toRead", "read":
            return 250

        default:
            return 300
        }
    }
    
    private var coverTitleAndBookProgres: some View {
        HStack(alignment: .top, spacing: 12) {
            Group {
                if let coverImage {
                    Image(uiImage: coverImage)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 120, height: 160)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .shadow(color: .black.opacity(0.15), radius: 8, x: 0, y: 4)
                        .padding(.bottom, 10)
                } else if isLoadingCover {
                    ProgressView()
                        .scaledToFit()
                        .frame(width: 120, height: 160)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .shadow(color: .black.opacity(0.15), radius: 8, x: 0, y: 4)
                        .padding(.bottom, 10)
                } else {
                    Image("no-cover")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 120, height: 160)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                }
            }
            
            VStack(alignment: .leading, spacing: 6) {
                
                let authors = currentBook.book.bookAuthors
                    .map { $0.author.name }
                    .joined(separator: ", ")
                
                Text(currentBook.book.title)
                    .font(.title.bold())
                    .lineLimit(2)
                    .foregroundStyle(.white)
                    .padding(.bottom, 10)
                
                Text(authors)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.75))
                    .padding(.bottom, 10)
                
                // LEYENDO
                if currentBook.status.name == "reading" {
                    if let startedAt = currentBook.startedAt,
                       !startedAt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Label(
                            String(format: String(localized: "reading_started_on"), formatDate(startedAt)),
                            systemImage: "calendar"
                        )
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            .white.opacity(0.12),
                            in: Capsule()
                        )
                        .overlay {
                            Capsule()
                                .stroke(
                                    .white.opacity(0.20),
                                    lineWidth: 1
                                )
                        }
                        .foregroundStyle(.white)
                        .fontWeight(.semibold)
                        .fixedSize(horizontal: false, vertical: true)
                    }

                    if let currentPage = currentBook.currentPage,
                       let totalPages = currentBook.edition.numberOfPages,
                       totalPages > 0  {

                        Text(String(format: String(localized: "reading_progress_percentage"), progressPercentage))
                            .font(.subheadline)
                            .foregroundStyle(.white)

                        ProgressView(value: progress)
                            .tint(AppColors.accent)

                        Text(
                            String(format: String(localized: "reading_page_position"), currentPage, totalPages)
                        )
                        .font(.footnote)
                        .foregroundStyle(.white)

                    } else if let currentPage = currentBook.currentPage {
                        Text(String(format: String(localized: "reading_page_number"), currentPage))
                            .font(.footnote)
                            .foregroundStyle(.white)
                    }
                }
                
                // POR LEER
                if currentBook.status.name == "toRead" {
                    Label (
                        String(String(localized: "reading_not_started")),
                        systemImage: "tray"
                    )
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        .white.opacity(0.12),
                        in: Capsule()
                    )
                    .overlay {
                        Capsule()
                            .stroke(
                                .white.opacity(0.20),
                                lineWidth: 1
                            )
                    }
                    .foregroundStyle(.white)
                    .fontWeight(.semibold)
                    .fixedSize(horizontal: false, vertical: true)
                }
                
                // LEÍDO
                if currentBook.status.name == "read" {
                    if let finishedAt = currentBook.finishedAt {
                        Label(
                            String(format: String(localized: "reading_finished_on"), formatDate(finishedAt)),
                            systemImage: "checkmark.circle"
                        )
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            .white.opacity(0.12),
                            in: Capsule()
                        )
                        .overlay {
                            Capsule()
                                .stroke(
                                    .white.opacity(0.20),
                                    lineWidth: 1
                                )
                        }
                        .foregroundStyle(.white)
                        .fontWeight(.semibold)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
    }
    
    private func removeBook() async {
        guard !isRemovingBook else { return }

        isRemovingBook = true
        defer { isRemovingBook = false }

        do {
            try await libraryViewModel.removeBook(
                userBookId: currentBook.userBookId
            )
            AppHaptics.success()
            dismiss()
        } catch {
            AppHaptics.error()
            removeError = String(localized: "library_remove_error")
        }
    }
    
    
}
