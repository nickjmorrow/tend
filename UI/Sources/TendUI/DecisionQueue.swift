import Foundation

/// Signed decisions that haven't reached the hub yet. They are kept on disk in the order he made them, so a decision
/// made with no connection (or just before the app quit) still arrives, and arrives in order.
public actor DecisionQueue {
    public struct Entry: Codable, Equatable, Sendable {
        public let statement: Data
        public let signature: Data

        public init(statement: Data, signature: Data) {
            self.statement = statement
            self.signature = signature
        }
    }

    /// Sends one decision and returns the hub's HTTP status.
    public typealias Send = @Sendable (Entry) async throws -> Int

    /// Answers after which an entry is finished: taken, the change moved on, or the hub will never accept it.
    static let settled: Set<Int> = [200, 409, 403]

    private let file: URL
    private var entries: [Entry]

    public init(file: URL) {
        self.file = file
        entries = (try? JSONDecoder().decode([Entry].self, from: Data(contentsOf: file))) ?? []
    }

    public var waiting: [Entry] { entries }

    public func add(_ entry: Entry) throws {
        entries.append(entry)
        try save()
    }

    /// Sends from the front until the queue is empty or the hub can't be reached. Returns the statuses it got, in
    /// order; anything not settled (a network error, a 5xx) stops the run and keeps that entry at the front.
    @discardableResult
    public func flush(_ send: Send) async -> [Int] {
        var answers: [Int] = []
        while let next = entries.first {
            guard let status = try? await send(next) else { break }
            answers.append(status)
            guard Self.settled.contains(status) else { break }
            entries.removeFirst()
            try? save()
        }
        return answers
    }

    private func save() throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(entries).write(to: file, options: [.atomic])
    }
}
