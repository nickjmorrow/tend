import Testing
@testable import TendUI

@Suite struct ReviewStoreTests {
    private let changes = [
        Change(id: "a", section: .rules, kind: "New rule", tone: .added, location: "R1", title: "A", after: "a", origin: .job(reason: "")),
        Change(id: "b", section: .memory, kind: "New memory", tone: .added, location: "m1", title: "B", after: "b", origin: .job(reason: ""), readOutsideText: true),
        Change(id: "c", section: .rules, kind: "New rule", tone: .added, location: "R2", title: "C", after: "c", origin: .job(reason: "")),
        Change(id: "d", section: .guards, kind: "Guard changed", tone: .guarded, location: "voice", title: "D", summary: "d", origin: .job(reason: "")),
    ]

    @Test func decidingMovesToTheNextUndecided() {
        let store = ReviewStore(changes: changes)
        store.decide(.keep, for: "a")
        #expect(store.selectedID == "b")
    }

    @Test func nextUndecidedWrapsAround() {
        let store = ReviewStore(changes: changes)
        store.decide(.keep, for: "a")
        store.selectedID = "d"
        store.decide(.keep, for: "d")
        #expect(store.selectedID == "b")
    }

    @Test func filterKeepsTheNextPickInsideIt() {
        let store = ReviewStore(changes: changes)
        store.show(.section(.rules))
        #expect(store.visible.map(\.id) == ["a", "c"])
        store.decide(.keep, for: "a")
        #expect(store.selectedID == "c")
    }

    @Test func lookCloselyHoldsOutsideTextAndGuards() {
        let store = ReviewStore(changes: changes)
        store.show(.lookClosely)
        #expect(store.visible.map(\.id) == ["b", "d"])
    }

    @Test func tallies() {
        let store = ReviewStore(changes: changes)
        store.decide(.drop(reason: "Not true anymore"), for: "a")
        store.decide(.reword(note: "shorter"), for: "b")
        #expect(store.droppedCount == 1)
        #expect(store.rewordCount == 1)
        #expect(store.goingLiveCount == 2)
        #expect(store.undecidedCount(in: .section(.rules)) == 1)
    }

    @Test func undoReturnsAChangeToTheQueue() {
        let store = ReviewStore(changes: changes)
        store.decide(.keep, for: "a")
        store.undo("a")
        #expect(store.decision(for: "a") == nil)
        #expect(store.undecidedCount == 4)
    }

    @Test func mergeWaitsForTheConflictFix() {
        let store = ReviewStore(changes: changes, hasConflict: true)
        #expect(store.merge() == false)
        store.fixConflict()
        #expect(store.merge() == true)
        #expect(store.isMerged)
    }
}
