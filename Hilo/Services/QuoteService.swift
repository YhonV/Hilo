//
//  QuoteService.swift
//  Hilo
//
//  Created by Cactu on 25-09-26.
//
import Foundation
import Supabase

class QuoteService {
    init() {}
    static let shared = QuoteService()
    
    // MARK: - Guardar cita del libro
    func saveQuote(request: CreateQuoteParams) async throws -> Quote {
        try await supabase.from("quotes").insert(request).select().single().execute().value
    }
    
    // MARK: -  Obtener todos las citas asociadas a un libro
    func getQuotes(userBookId: UUID) async throws -> [Quote] {
        try await collectionPages(identifiedBy: \.id) { range in
            try await supabase
                .from("quotes")
                .select()
                .eq("user_book_id", value: userBookId)
                .order("created_at", ascending: false)
                .order("id", ascending: true)
                .range(from: range.lowerBound, to: range.upperBound)
                .execute()
                .value
        }
    }
    
    // MARK: -  Obtener todos las citas del usuario
    func getAllQuotes(userId: UUID) async throws -> [Quote] {
        try await collectionPages(identifiedBy: \.id) { range in
            try await supabase
                .from("quotes")
                .select("""
                    *,
                    user_book!inner(
                        user_id,
                        books(title),
                        book_editions(cover_url, number_of_pages)
                    )
                    """)
                .eq("user_book.user_id", value: userId)
                .order("created_at", ascending: false)
                .order("id", ascending: true)
                .range(from: range.lowerBound, to: range.upperBound)
                .execute()
                .value
        }
    }
    
    // Inicio only needs quotes from the matching local calendar days.
    func memoryQuotes(userId: UUID, windows: [ReadingMemory.Window]) async throws -> [MemoryQuote] {
        guard !windows.isEmpty else { return [] }
        let filter = windows.map { window in
            let start = window.dates.lowerBound.ISO8601Format()
            let end = window.dates.upperBound.ISO8601Format()
            return "and(created_at.gte.\(start),created_at.lt.\(end))"
        }.joined(separator: ",")
        return try await collectionPages(identifiedBy: \.id) { range in
            try await supabase
                .from("quotes")
                .select("id,user_book_id,content,created_at,user_book!inner(user_id)")
                .eq("user_book.user_id", value: userId)
                .is("user_book.deleted_at", value: nil)
                .or(filter)
                .order("created_at", ascending: true)
                .order("id", ascending: true)
                .range(from: range.lowerBound, to: range.upperBound)
                .execute()
                .value
        }
    }

    // MARK: - Eliminar cita del usuario
    func deleteQuote(quoteId: UUID) async throws {
        try await supabase.from("quotes").delete().eq("id", value: quoteId).execute()
    }
    
    // MARK: - Editar cita
    func updateQuote(quoteId: UUID, request: UpdateQuoteParams) async throws -> Quote {
        try await supabase.from("quotes").update(request).eq("id", value: quoteId).select().single().execute().value
    }

    func updateQuoteTemplate(quoteId: UUID, templateId: Int) async throws -> Quote {
        try await supabase
            .from("quotes")
            .update(UpdateQuoteTemplateParams(templateId: templateId))
            .eq("id", value: quoteId)
            .select()
            .single()
            .execute()
            .value
    }
}
