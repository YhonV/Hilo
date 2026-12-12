import Foundation

/// Stats and reminder eligibility require a complete snapshot. Don't publish a
/// partial library if any page fails, or count an item twice at a moving boundary.
@MainActor
func collectionPages<Row>(identifiedBy id: KeyPath<Row, UUID>,
                          fetch: (ClosedRange<Int>) async throws -> [Row]) async throws -> [Row] {
    let size = 200
    var result: [Row] = []
    var seen = Set<UUID>()
    var offset = 0
    while true {
        try Task.checkCancellation()
        let page = try await fetch(offset...(offset + size - 1))
        let fresh = page.filter { seen.insert($0[keyPath: id]).inserted }
        result.append(contentsOf: fresh)
        if page.count < size { return result }
        guard !fresh.isEmpty else { throw URLError(.badServerResponse) }
        offset += page.count
    }
}
