import CryptoKit
import Foundation
import Testing
@testable import TendUI

@Suite struct HubTests {
    private let card = """
    {"id": "0123456789abcdef", "item": "R1", "kind": "rule", "lane": "full", "path": "RULES.md", "title": "R1",
     "before": "- [R1] Be brief.\\n", "after": "- [R1] Be short.\\n", "patch": "--- a\\n+++ b\\n",
     "change_hash": "\(String(repeating: "ab", count: 32))",
     "origin": {"source": "daily-lessons", "quote": "too long", "untrusted": true},
     "group": null, "reviewable": true, "whole": false, "anchors": []}
    """

    private func change() throws -> Change {
        try JSONDecoder().decode(HubCard.self, from: Data(card.utf8)).change
    }

    @Test func cardDecodesFromHubJSON() throws {
        let change = try change()
        #expect(change.id == "0123456789abcdef" && change.item == "R1" && change.lane == .full)
        #expect(change.section == .rules && change.kind == "Rule changed" && change.location == "R1 · RULES.md")
        #expect(change.before == "- [R1] Be brief.\n" && change.after == "- [R1] Be short.\n")
        #expect(change.origin == .you(quote: "too long") && change.readOutsideText)
        #expect(change.changeHash == String(repeating: "ab", count: 32))
    }

    @Test func changesAnswerDecodes() throws {
        let json = "{\"base\": \"abc\", \"cards\": [\(card)], \"decided\": {\"0123456789abcdef\": \"keep\"}}"
        let answer = try JSONDecoder().decode(HubChanges.self, from: Data(json.utf8))
        #expect(answer.cards.count == 1 && answer.decided == ["0123456789abcdef": "keep"])
    }

    @Test func statementHasTheFieldsTheHubReads() throws {
        let builder = StatementBuilder(keyID: "feedfacefeedface", now: { Date(timeIntervalSince1970: 1_795_000_000) })
        let raw = try builder.statement(.drop(reason: "too curt"), for: try change())
        let fields = try #require(JSONSerialization.jsonObject(with: raw) as? [String: Any])
        #expect(fields["v"] as? Int == 1 && fields["decision"] as? String == "drop")
        #expect(fields["patch"] as? String == String(repeating: "ab", count: 32))
        #expect(fields["item"] as? String == "R1" && fields["lane"] as? String == "full")
        #expect(fields["device"] as? String == "feedfacefeedface" && fields["note"] as? String == "too curt")
        #expect((fields["at"] as? String)?.hasSuffix("Z") == true)
        let keep = try builder.statement(.keep, for: try change())
        #expect(try #require(JSONSerialization.jsonObject(with: keep) as? [String: Any])["note"] == nil)
    }

    @Test func oneStatementPerCardEachWithItsOwnSignature() async throws {
        let signer = MemorySigner()
        let builder = StatementBuilder(keyID: signer.keyID)
        let first = try change()
        let second = Change(id: "x", section: .skills, kind: "", tone: .changed, location: "", title: "", origin: .job(reason: ""),
                            lane: .light, item: "skills/tea/SKILL.md#Leaves", changeHash: String(repeating: "cd", count: 32))
        var signed: [(Data, Data)] = []
        for change in [first, second] {
            let raw = try builder.statement(.keep, for: change)
            signed.append((raw, try await signer.sign(raw)))
        }
        #expect(signed[0].0 != signed[1].0)
        let key = try P256.Signing.PublicKey(derRepresentation: signer.publicKeyDER)
        for (raw, signature) in signed {
            #expect(key.isValidSignature(try P256.Signing.ECDSASignature(derRepresentation: signature), for: raw))
        }
    }

    @Test func keyIDIsTheStartOfTheDERHash() {
        let signer = MemorySigner()
        let whole = SHA256.hash(data: signer.publicKeyDER).map { String(format: "%02x", $0) }.joined()
        #expect(signer.keyID.count == 16 && whole.hasPrefix(signer.keyID))
        #expect(signer.publicKeyPEM.contains("BEGIN PUBLIC KEY"))
    }

    /// Prints a signed statement for the harness test that checks the app's format against the hub's verifier:
    /// TEND_WRITE_FIXTURE=<file> swift test --filter writesAFixture
    @Test func writesAFixtureForTheHarness() async throws {
        guard let path = ProcessInfo.processInfo.environment["TEND_WRITE_FIXTURE"] else { return }
        let signer = MemorySigner()
        let raw = try StatementBuilder(keyID: signer.keyID).statement(.reword(note: "say \"please\" — nicely"), for: try change())
        let fixture = ["public_key_pem": signer.publicKeyPEM, "key_id": signer.keyID,
                       "statement": raw.base64EncodedString(), "signature": try await signer.sign(raw).base64EncodedString()]
        try JSONSerialization.data(withJSONObject: fixture, options: [.sortedKeys, .prettyPrinted]).write(to: URL(fileURLWithPath: path))
    }
}

@Suite struct DecisionQueueTests {
    private func file() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "tend-tests-\(UUID().uuidString)/queue.json")
    }

    private func entry(_ text: String) -> DecisionQueue.Entry {
        .init(statement: Data(text.utf8), signature: Data("sig".utf8))
    }

    private actor Sent {
        var statements: [String] = []
        func add(_ entry: DecisionQueue.Entry) { statements.append(String(decoding: entry.statement, as: UTF8.self)) }
    }

    @Test func sendsInOrderAndSurvivesRelaunch() async throws {
        let file = file()
        let before = DecisionQueue(file: file)
        try await before.add(entry("one"))
        try await before.add(entry("two"))
        let after = DecisionQueue(file: file)           // the app was quit and opened again
        let sent = Sent()
        let answers = await after.flush { entry in await sent.add(entry); return 200 }
        #expect(answers == [200, 200])
        #expect(await sent.statements == ["one", "two"])
        #expect(await DecisionQueue(file: file).waiting.isEmpty)
    }

    @Test func entryIsDroppedWhenTheChangeMovedOn() async throws {
        let queue = DecisionQueue(file: file())
        try await queue.add(entry("stale"))
        try await queue.add(entry("fine"))
        #expect(await queue.flush { $0.statement == Data("stale".utf8) ? 409 : 200 } == [409, 200])
        #expect(await queue.waiting.isEmpty)
    }

    @Test func unreachableHubKeepsEverythingInOrder() async throws {
        let file = file()
        let queue = DecisionQueue(file: file)
        try await queue.add(entry("one"))
        try await queue.add(entry("two"))
        #expect(await queue.flush { _ in throw URLError(.notConnectedToInternet) } == [])
        #expect(await queue.flush { _ in 502 } == [502])
        #expect(await DecisionQueue(file: file).waiting == [entry("one"), entry("two")])
    }
}
