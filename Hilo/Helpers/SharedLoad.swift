import Foundation

/// One publisher per resource. A write during a fetch invalidates that snapshot
/// before it can reach the UI, even if the network request ignores cancellation.
@MainActor
final class SharedLoad {
    private var task: Task<Void, Error>?
    private var revision = 0
    private var key: UUID?

    func invalidate() {
        revision += 1
    }

    func run<Value>(for id: UUID, fetch: @escaping @MainActor () async throws -> Value,
                    publish: @escaping @MainActor (Value) -> Void) async throws {
        if key == id, let task {
            try await task.value
            return
        }
        task?.cancel()
        key = id
        let next = Task {
            defer { if !Task.isCancelled { task = nil } }
            while true {
                try Task.checkCancellation()
                let version = revision
                let result = try await fetch()
                try Task.checkCancellation()
                guard revision == version else { continue }
                publish(result)
                return
            }
        }
        task = next
        try await next.value
    }
}
