import Foundation

/// One card as the hub sends it (the harness's `ops/tend/cards.py` Card).
public struct HubCard: Decodable, Sendable {
    public struct Origin: Decodable, Sendable {
        public let source: String
        public let quote: String
        public let untrusted: Bool
    }

    public let id: String
    public let item: String
    public let kind: String
    public let lane: String
    public let path: String
    public let title: String
    public let before: String?
    public let after: String?
    public let patch: String
    public let changeHash: String
    public let origin: Origin
    public let group: String?
    public let reviewable: Bool

    enum CodingKeys: String, CodingKey {
        case id, item, kind, lane, path, title, before, after, patch, origin, group, reviewable
        case changeHash = "change_hash"
    }

    /// Sources that are scheduled jobs, not a chat with him.
    static let jobSources = ["daily-lessons", "weekly", "night-shift", "job"]

    public var change: Change {
        let section: Change.Section = switch kind {
        case "rule": .rules
        case "memory": .memory
        case "skill": .skills
        case "manual": .manuals
        default: lane == "full" ? .guards : .code
        }
        let tone: Change.Tone = if section == .guards { .guarded }
            else if before == nil { .added }
            else if after == nil { .removed }
            else { .changed }
        let from: Change.Origin = if !origin.quote.isEmpty { .you(quote: origin.quote) }
            else if Self.jobSources.contains(where: { origin.source.hasPrefix($0) }) { .job(reason: "") }
            else { .chat(note: origin.source == "unknown" ? "" : "From: \(origin.source)") }
        let verb = before == nil ? "added" : after == nil ? "removed" : "changed"
        return Change(id: id, section: section, kind: "\(section.noun) \(verb)", tone: tone,
                      location: title == path ? path : "\(title) · \(path)", title: title, before: before, after: after,
                      summary: reviewable ? nil : "This file isn't text, so it can't be shown or kept here.",
                      origin: from, readOutsideText: origin.untrusted, group: group,
                      lane: Change.Lane(rawValue: lane) ?? .full, item: item, changeHash: changeHash)
    }
}

public struct HubChanges: Decodable, Sendable {
    public let base: String
    public let cards: [HubCard]
    /// Card id to "keep", "drop" or "reword".
    public let decided: [String: String]
}

public struct HubStatus: Decodable, Sendable {
    public let keptWaiting: Int
    public let nextBatch: String
    public let sending: Bool

    enum CodingKeys: String, CodingKey {
        case keptWaiting = "kept_waiting"
        case nextBatch = "next_batch"
        case sending
    }
}

/// Talks to Tend's hub on the home server (private network only). It holds no secret: decisions are trusted for their signatures.
public struct HubClient: Sendable {
    public struct BadAnswer: Error, Equatable { public let status: Int }

    public let base: URL
    private let session: URLSession

    public init(base: URL, session: URLSession = .shared) {
        self.base = base
        self.session = session
    }

    public func changes() async throws -> HubChanges { try await get("v1/changes") }
    public func log() async throws -> [HubCard] {
        struct Log: Decodable { let cards: [HubCard] }
        return try await get("v1/log", as: Log.self).cards
    }
    public func status() async throws -> HubStatus { try await get("v1/status") }

    /// Hands the hub one signed decision. Returns the HTTP status: 200 taken, 409 the change moved on, 403 not his.
    public func send(statement: Data, signature: Data) async throws -> Int {
        let body = ["statement": statement.base64EncodedString(), "signature": signature.base64EncodedString()]
        return try await post("v1/decisions", body: JSONSerialization.data(withJSONObject: body))
    }

    /// Asks the hub to send a batch now. 202 started, 409 one is already going.
    public func sendNow() async throws -> Int { try await post("v1/send", body: Data("{}".utf8)) }

    private func get<T: Decodable>(_ path: String, as _: T.Type = T.self) async throws -> T {
        let (data, answer) = try await session.data(from: base.appending(path: path))
        let status = (answer as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw BadAnswer(status: status) }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func post(_ path: String, body: Data) async throws -> Int {
        var request = URLRequest(url: base.appending(path: path))
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let (_, answer) = try await session.data(for: request)
        return (answer as? HTTPURLResponse)?.statusCode ?? 0
    }
}
