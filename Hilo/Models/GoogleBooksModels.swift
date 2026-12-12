//
//  GoogleBooksModels.swift
//  Hilo
//
//  Created by Cactu on 09-10-26.
//

nonisolated struct GoogleBooksMetadataResponse: Decodable {
    let items: [GoogleBooksMetadataItem]?
}

nonisolated struct GoogleBooksMetadataItem: Decodable {
    let volumeInfo: GoogleBooksMetadataVolumeInfo
}

nonisolated struct GoogleBooksMetadataVolumeInfo: Decodable {
    let title: String?
    let authors: [String]?
    let description: String?
    let language: String?
    let industryIdentifiers: [GoogleBooksIndustryIdentifier]?
}

nonisolated struct GoogleBooksIndustryIdentifier: Decodable {
    let type: String
    let identifier: String
}
