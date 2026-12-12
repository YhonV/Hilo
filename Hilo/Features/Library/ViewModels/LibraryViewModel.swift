//
//  LibraryViewModel.swift
//  Hilo
//
//  Created by Cactu on 18-09-26.
//
import SwiftUI

@MainActor
@Observable
final class LibraryViewModel {
    // MARK: - Servicios
    private let libraryService = LibraryService()
    
    // MARK: - Objetos
    var userBooks: [UserLibraryBook] = []
    private(set) var lastReadingAction: Date?
    private var loadedUserID: UUID?
    private(set) var loadFailed = false
    private var loadedAt: Date?
    private let load = SharedLoad()
    private(set) var revision = 0
    private(set) var readingRevision = 0

    private func didWrite() {
        load.invalidate()
        revision += 1
        readingRevision += 1
    }
    
    func hasLoadedBooks(for userID: UUID) -> Bool { loadedUserID == userID }

    // MARK: - Obtener los libros del usuario
    func getUserBooks(userId: UUID) async throws {
        if loadedUserID == userId, let loadedAt, Date().timeIntervalSince(loadedAt) < 300 { return }
        try await refreshUserBooks(userId: userId)
    }

    func refreshUserBooks(userId: UUID, afterSave: Bool = false) async throws {
        if afterSave {
            load.invalidate()
            loadedAt = nil
            readingRevision += 1
        }
        try await load.run(for: userId) { [self] in
            loadFailed = false
            do {
                return try await libraryService.getUsersBook(userId: userId)
            } catch {
                if !Task.isCancelled { loadFailed = true }
                throw error
            }
        } publish: { [self] books in
            userBooks = books
            loadedUserID = userId
            loadedAt = Date()
            revision += 1
        }
    }

    // MARK: - Actualizar progreso de lectura
    func updateBookProgres(userBookId: UUID,currentPage: Int) async throws {
        let previousPage = userBooks.first { $0.userBookId == userBookId }?.currentPage ?? 0
        try await libraryService.updateBookProgress(userBookId: userBookId, currentPage: currentPage)
        didWrite()
        if currentPage > previousPage { lastReadingAction = Date() }
        if let index = userBooks.firstIndex(
            where: { $0.userBookId == userBookId }
        ) {
            userBooks[index].currentPage = currentPage
            moveToFront(at: index)
        }
    }
    
    // MARK: - Actualizar libro de leído a leyendo
    func restartReading(userBookId: UUID) async throws {

        let updatedBook = try await libraryService.restartReading(userBookId: userBookId)
        didWrite()
        lastReadingAction = Date()

        if let index = userBooks.firstIndex(
            where: { $0.userBookId == userBookId }
        ) {
            userBooks[index].statusId = updatedBook.statusId
            userBooks[index].status = LibraryStatus(
                name: statusName(from: updatedBook.statusId)
            )
            userBooks[index].currentPage = updatedBook.currentPage
            userBooks[index].startedAt = updatedBook.startedAt
            userBooks[index].finishedAt = updatedBook.finishedAt
            moveToFront(at: index)
        }
    }
    
    // MARK: - Finalizar lectura

    func finishReading(userBookId: UUID) async throws {

        let updatedBook = try await libraryService.finishReading(
            userBookId: userBookId
        )
        didWrite()
        lastReadingAction = Date()

        if let index = userBooks.firstIndex(
            where: { $0.userBookId == userBookId }
        ) {
            userBooks[index].statusId = updatedBook.statusId

            userBooks[index].status = LibraryStatus(
                name: statusName(from: updatedBook.statusId)
            )

            userBooks[index].currentPage = updatedBook.currentPage
            userBooks[index].startedAt = updatedBook.startedAt
            userBooks[index].finishedAt = updatedBook.finishedAt
            moveToFront(at: index)
        }
    }
    
    // Only successful writes change recency; keep all other books in their current order.
    private func moveToFront(at index: Int) {
        guard index != 0 else { return }
        let updatedBook = userBooks.remove(at: index)
        userBooks.insert(updatedBook, at: 0)
    }

    private func statusName(from statusId: Int) -> String {
        switch statusId {
        case 1:
            return "reading"
        case 2:
            return "read"
        case 3:
            return "toRead"
        default:
            return ""
        }
    }
    
    // MARK: - Quitar libro de la biblioteca
    func removeBook(userBookId: UUID) async throws {
        try await libraryService.removeBookFromLibrary(userBookId: userBookId)

        didWrite()
        userBooks.removeAll {
            $0.userBookId == userBookId
        }
    }
}
