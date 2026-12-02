import Testing
@testable import TendUI

@Suite struct WordDiffTests {
    private func joined(_ segments: [WordDiff.Segment], keeping kinds: Set<WordDiff.Kind>) -> String {
        segments.filter { kinds.contains($0.kind) }.map(\.text).joined()
    }

    @Test func identicalTextIsOneUnchangedSegment() {
        let segments = WordDiff.segments(from: "keep this rule", to: "keep this rule")
        #expect(segments == [WordDiff.Segment(text: "keep this rule", kind: .same)])
    }

    @Test func addedWordsAreMarkedAdded() {
        let segments = WordDiff.segments(from: "commit on main", to: "commit on main often")
        #expect(segments.last == WordDiff.Segment(text: " often", kind: .added))
    }

    @Test func removedWordsAreMarkedRemoved() {
        let segments = WordDiff.segments(from: "never ask first", to: "never ask")
        #expect(segments.contains(WordDiff.Segment(text: " first", kind: .removed)))
    }

    @Test func rewrittenPhraseReadsAsOneRemovedThenOneAdded() {
        let segments = WordDiff.segments(from: "In any of his repos, merge", to: "In his repos except this one, merge")
        #expect(segments.map(\.kind) == [.same, .removed, .added, .same])
    }

    @Test func diffRebuildsBothSides() {
        let before = "In any of his repos, Claude may merge branches into main locally without asking."
        let after = "In his repos except this one, work on main and commit without asking."
        let segments = WordDiff.segments(from: before, to: after)
        #expect(joined(segments, keeping: [.same, .removed]) == before)
        #expect(joined(segments, keeping: [.same, .added]) == after)
    }
}
