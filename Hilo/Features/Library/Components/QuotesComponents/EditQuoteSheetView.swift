//
//  EditQuoteSheetView.swift
//  Hilo
//
//  Created by Cactu on 27-09-26.
//

import SwiftUI

struct EditQuoteSheetView: View {
    let quote: Quote
    let totalPages: Int?

    @State private var quoteText: String
    @State private var pageText: String

    @State private var showScanner = false
    @State private var isSaving = false
    @State private var validationMessage: String?
    @State private var saveErrorMessage: String?
    @State private var showSaveError = false

    @Environment(\.dismiss) private var dismiss
    @Environment(QuoteViewModel.self) private var quoteViewModel

    init(quote: Quote, totalPages: Int?) {
        self.quote = quote
        self.totalPages = totalPages

        _quoteText = State(initialValue: quote.content)
        _pageText = State(
            initialValue: quote.pageNumber.map(String.init) ?? ""
        )
    }

    var body: some View {
        QuoteComposerView(
            quoteText: $quoteText,
            pageText: $pageText,
            validationMessage: $validationMessage,
            isSaving: isSaving,
            onSave: {
                Task {
                    do {
                        try await updateQuote()
                    } catch {
                        saveErrorMessage =
                            String(localized: "quote_update_error")

                        AppHaptics.error()
                        showSaveError = true
                    }
                }
            },
            onCamera: {
                if !isSaving { showScanner = true }
            }
        )
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .fullScreenCover(isPresented: $showScanner) {
            QuoteScannerView { text in quoteText = text }
        }
        .alert(
            String(localized: "update_error_title"),
            isPresented: $showSaveError
        ) {
            Button(String(localized: "common_ok"), role: .cancel) { }
        } message: {
            Text(
                saveErrorMessage
                ?? String(localized: "unexpected_error")
            )
        }
    }

    private func updateQuote() async throws {
        guard !isSaving else { return }
        guard let input = checkInput() else {
            AppHaptics.error()
            return
        }

        isSaving = true
        defer {
            isSaving = false
        }

        try await quoteViewModel.updateQuote(
            quoteId: quote.id,
            content: input.content,
            pageNumber: input.pageNumber
        )

        AppHaptics.success()
        dismiss()
    }

    private func checkInput()
        -> (content: String, pageNumber: Int?)? {

        validationMessage = nil

        let content = quoteText
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let page = pageText
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !content.isEmpty else {
            return nil
        }

        if page.isEmpty {
            return (
                content: content,
                pageNumber: nil
            )
        }

        guard let pageNumber = Int(page),
              pageNumber > 0 else {
            validationMessage =
                String(localized: "quote_invalid_page")

            return nil
        }

        if let totalPages,
           totalPages > 0,
           pageNumber > totalPages {

            validationMessage =
                String(format: String(localized: "book_total_pages_message"), totalPages)

            return nil
        }

        return (
            content: content,
            pageNumber: pageNumber
        )
    }
}
