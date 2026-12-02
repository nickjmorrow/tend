import Foundation
import Observation

/// What the sidebar can show.
public enum Filter: Hashable, Sendable {
    case everything
    case lookClosely
    case section(Change.Section)

    public var title: String {
        switch self {
        case .everything: "Everything"
        case .lookClosely: "Look closely"
        case .section(let section): section.title
        }
    }

    func includes(_ change: Change) -> Bool {
        switch self {
        case .everything: true
        case .lookClosely: change.needsCloseLook
        case .section(let section): change.section == section
        }
    }
}

/// The review session: which changes he's decided on and what's selected. In-memory only for now.
@Observable
public final class ReviewStore {
    public let changes: [Change]
    public private(set) var decisions: [Change.ID: Decision] = [:]
    public private(set) var filter: Filter = .everything
    public var selectedID: Change.ID?
    public private(set) var hasConflict: Bool
    public private(set) var isMerged = false

    public init(changes: [Change] = SampleChanges.all, hasConflict: Bool = true) {
        self.changes = changes
        self.hasConflict = hasConflict
        selectedID = changes.first?.id
    }

    public var visible: [Change] { changes.filter(filter.includes) }
    public var selected: Change? { changes.first { $0.id == selectedID } }
    public var decidedCount: Int { decisions.count }
    public var undecidedCount: Int { changes.count - decisions.count }
    public var droppedCount: Int { decisions.values.filter { if case .drop = $0 { true } else { false } }.count }
    public var rewordCount: Int { decisions.values.filter { if case .reword = $0 { true } else { false } }.count }
    /// Kept plus undecided: everything that goes live on merge except drops and rewordings.
    public var goingLiveCount: Int { changes.count - droppedCount - rewordCount }
    /// The next change he hasn't decided, in the order he reviews them.
    public var nextUndecided: Change? { changes.first { decisions[$0.id] == nil } }

    public func undecidedCount(in filter: Filter) -> Int {
        changes.filter { filter.includes($0) && decisions[$0.id] == nil }.count
    }

    public func decision(for id: Change.ID) -> Decision? { decisions[id] }

    public func show(_ filter: Filter) {
        self.filter = filter
        let shown = visible
        selectedID = (shown.first { decisions[$0.id] == nil } ?? shown.first)?.id
    }

    /// Records the decision and moves to the next undecided change in the current list.
    public func decide(_ decision: Decision, for id: Change.ID) {
        decisions[id] = decision
        let shown = visible
        guard let index = shown.firstIndex(where: { $0.id == id }) else { return }
        for offset in 1...shown.count {
            let candidate = shown[(index + offset) % shown.count]
            if decisions[candidate.id] == nil {
                selectedID = candidate.id
                return
            }
        }
    }

    public func undo(_ id: Change.ID) {
        decisions[id] = nil
    }

    public func related(to change: Change) -> [Change] {
        guard let group = change.group else { return [] }
        return changes.filter { $0.group == group && $0.id != change.id }
    }

    /// Prototype stand-in for Claude merging the live versions into dev.
    public func fixConflict() {
        hasConflict = false
    }

    @discardableResult
    public func merge() -> Bool {
        guard !hasConflict else { return false }
        isMerged = true
        return true
    }

    public func startOver() {
        decisions = [:]
        isMerged = false
        show(.everything)
    }
}
