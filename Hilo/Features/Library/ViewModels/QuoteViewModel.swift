//
//  QuoteViewModel.swift
//  Hilo
//
//  Created by Cactu on 25-09-26.
//
import SwiftUI

@MainActor
@Observable
final class QuoteViewModel {
    // MARK: - Servicios
    private let quoteService = QuoteService()
    
    // MARK: - Objetos
    var quotes: [Quote] = []
    var userQuotes: [Quote] = []
    private var loadedUserID: UUID?
    
    // MARK: - Guardar citas
    func saveQuote(book: UserLibraryBook, content: String, pageNumber: Int?, sourceType: SourceTypeQuote) async throws {
        let param = CreateQuoteParams(
            userBookId: book.userBookId,
            content: content,
            pageNumber: pageNumber,
            sourceType: sourceType
        )
        var newQuote = try await quoteService.saveQuote(request: param)
        // Insert responses omit joined metadata. Use the book already displayed
        // so both collections can show the source immediately, without a reload.
        newQuote.bookContext = QuoteBookContext(
            book: QuoteBookInfo(title: book.book.title),
            edition: QuoteEditionInfo(
                coverURL: book.edition.coverUrl,
                numberOfPages: book.edition.numberOfPages
            )
        )
        quotes.append(newQuote)
        // Keep the profile collection in sync with the book detail collection.
        // Both screens share this view model, so returning to ProfileView is immediate.
        userQuotes.insert(newQuote, at: 0)
    }
    
    // MARK: - Obtener citas
    func getQuotes(userBookId: UUID) async throws {
        quotes = try await quoteService.getQuotes(userBookId: userBookId)
    }
    
    // MARK: - Eliminar cita
    func deleteQuote(quoteId: UUID) async throws {
        try await quoteService.deleteQuote(quoteId: quoteId)
        quotes.removeAll{$0.id == quoteId}
        userQuotes.removeAll { $0.id == quoteId }
    }
    
    // MARK: - Editar cita
    func updateQuote(quoteId: UUID, content: String, pageNumber: Int?) async throws {
        let params = UpdateQuoteParams(content: content, pageNumber: pageNumber)
        let updatedQuote = try await quoteService.updateQuote(quoteId: quoteId,request: params)

        if let index = quotes.firstIndex(where: { $0.id == quoteId }) {
            var replacement = updatedQuote
            replacement.bookContext = quotes[index].bookContext
            quotes[index] = replacement
        }
        if let index = userQuotes.firstIndex(where: { $0.id == quoteId }) {
            var replacement = updatedQuote
            replacement.bookContext = userQuotes[index].bookContext
            userQuotes[index] = replacement
        }
    }

    func updateQuoteTemplate(quoteId: UUID, templateId: Int) async throws {
        let updatedQuote = try await quoteService.updateQuoteTemplate(quoteId: quoteId, templateId: templateId)

        if let index = quotes.firstIndex(where: { $0.id == quoteId }) {
            var replacement = updatedQuote
            replacement.bookContext = quotes[index].bookContext
            quotes[index] = replacement
        }
        if let index = userQuotes.firstIndex(where: { $0.id == quoteId }) {
            var replacement = updatedQuote
            replacement.bookContext = userQuotes[index].bookContext
            userQuotes[index] = replacement
        }
    }
    
    // MARK: - Obtener todas las citas del usuario
    func getAllQuotes(userId: UUID) async throws {
        guard loadedUserID != userId else { return }
        userQuotes = try await quoteService.getAllQuotes(userId: userId)
        loadedUserID = userId
    }
}
