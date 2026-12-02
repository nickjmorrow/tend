import SwiftUI

/// The Mac (and iPad) review window: sections, the changes in one, and the change he's deciding on.
public struct ReviewSplitView: View {
    @Bindable var store: ReviewStore
    @State private var isMergeSheetShown = false

    public init(store: ReviewStore) {
        self.store = store
    }

    public var body: some View {
        NavigationSplitView {
            Sidebar(store: store)
                .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 260)
        } content: {
            ChangeList(store: store)
                .navigationSplitViewColumnWidth(min: 280, ideal: 330, max: 420)
        } detail: {
            VStack(spacing: 0) {
                if store.hasConflict {
                    ConflictBanner { store.fixConflict() }
                }
                if let change = store.selected {
                    ChangeDetail(store: store, change: change)
                        .id(change.id)
                } else {
                    ContentUnavailableView("Nothing selected", systemImage: "leaf", description: Text("Pick a change on the left."))
                }
            }
        }
        .tint(.moss)
        .toolbar {
            ToolbarItem(placement: .status) {
                ProgressSummary(store: store)
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Merge…") { isMergeSheetShown = true }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut("m", modifiers: [.command, .shift])
            }
        }
        .sheet(isPresented: $isMergeSheetShown) {
            MergeSheet(store: store) { isMergeSheetShown = false }
        }
    }
}

private struct Sidebar: View {
    let store: ReviewStore

    var body: some View {
        List(selection: Binding(get: { store.filter }, set: { if let filter = $0 { store.show(filter) } })) {
            Section {
                row(.everything, symbol: "tray.full")
                row(.lookClosely, symbol: "exclamationmark.triangle")
            }
            Section("Kinds") {
                ForEach(Change.Section.allCases) { section in
                    row(.section(section), symbol: section.symbol)
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("Tend")
    }

    private func row(_ filter: Filter, symbol: String) -> some View {
        let left = store.undecidedCount(in: filter)
        return Label(filter.title, systemImage: symbol)
            .badge(left)
            .tag(filter)
    }
}

private struct ChangeList: View {
    @Bindable var store: ReviewStore

    var body: some View {
        List(selection: $store.selectedID) {
            ForEach(store.visible) { change in
                ChangeRow(change: change, decision: store.decision(for: change.id))
                    .tag(change.id)
            }
        }
        .navigationTitle(store.filter.title)
        #if os(macOS)
        .navigationSubtitle("\(store.visible.count) changes")
        #endif
    }
}

private struct ChangeRow: View {
    let change: Change
    let decision: Decision?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                KindTag(change: change)
                if change.needsCloseLook && decision == nil {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .accessibilityLabel("Look closely")
                }
                Spacer()
                DecisionMark(decision: decision)
            }
            Text(change.title)
                .fontWeight(decision == nil ? .medium : .regular)
                .foregroundStyle(decision == nil ? .primary : .secondary)
                .strikethrough(isDropped)
                .lineLimit(2)
        }
        .padding(.vertical, 4)
    }

    private var isDropped: Bool {
        if case .drop = decision { true } else { false }
    }
}

private struct ConflictBanner: View {
    let fix: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
            Text("Two files clash with what's already live (RULES.md, a memory file). Claude has to untangle them before you can merge.")
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Ask Claude to fix", action: fix)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .foregroundStyle(.orange)
        .background(Color.orange.opacity(0.12))
    }
}

private struct ProgressSummary: View {
    let store: ReviewStore

    var body: some View {
        HStack(spacing: 10) {
            Text("\(store.decidedCount) of \(store.changes.count) decided")
                .font(.callout)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            ProgressView(value: Double(store.decidedCount), total: Double(store.changes.count))
                .frame(width: 110)
        }
    }
}

private struct ChangeDetail: View {
    enum Mode { case choosing, dropping, rewording }

    let store: ReviewStore
    let change: Change
    @State private var textMode: ChangeText.Mode = .changes
    @State private var mode: Mode = .choosing
    @State private var dropReason: String?
    @State private var draft = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        KindTag(change: change)
                        Text(change.location)
                            .font(.callout.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    Text(change.title)
                        .font(.title.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }

                if change.needsCloseLook {
                    CloseLookCallout(change: change)
                }

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        SectionHeading("The change")
                        Spacer()
                        if change.hasBeforeAndAfter {
                            Picker("View", selection: $textMode) {
                                ForEach(ChangeText.Mode.allCases) { Text($0.rawValue).tag($0) }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .fixedSize()
                        }
                    }
                    ChangeText(change: change, mode: textMode)
                        .font(.body)
                        .padding(16)
                        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.separator))
                    if change.isRemoval {
                        Text("This rule is deleted outright; nothing replaces it.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    SectionHeading("Why")
                    OriginView(origin: change.origin)
                }

                let related = store.related(to: change)
                if !related.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeading("Goes with")
                        HStack {
                            ForEach(related) { other in
                                Button {
                                    store.selectedID = other.id
                                } label: {
                                    HStack(spacing: 6) {
                                        Text(other.title)
                                        Text("· \(store.decision(for: other.id)?.label ?? "undecided")")
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .buttonStyle(.bordered)
                                .buttonBorderShape(.capsule)
                            }
                        }
                        Text("Dropping one of these usually means dropping all of them.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(32)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom) {
            decisionBar
                .padding(.horizontal, 32)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.bar)
        }
    }

    @ViewBuilder
    private var decisionBar: some View {
        if let decision = store.decision(for: change.id) {
            HStack(spacing: 12) {
                DecisionMark(decision: decision)
                if let note = decision.note {
                    Text("“\(note)”").foregroundStyle(.secondary)
                }
                Spacer()
                Button("Change my mind") { store.undo(change.id) }
            }
        } else {
            switch mode {
            case .choosing: choiceButtons
            case .dropping: dropForm
            case .rewording: rewordForm
            }
        }
    }

    private var choiceButtons: some View {
        HStack(spacing: 10) {
            Button("Keep") { store.decide(.keep, for: change.id) }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut("k", modifiers: [])
            Button("Reword…") { mode = .rewording }
                .keyboardShortcut("r", modifiers: [])
            Button("Drop…", role: .destructive) { mode = .dropping }
                .keyboardShortcut("d", modifiers: [])
            Spacer()
            Text("K keep · R reword · D drop")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .controlSize(.large)
    }

    private var dropForm: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Why drop it? Claude learns from this.").fontWeight(.semibold)
            HStack {
                ForEach(dropReasons, id: \.self) { reason in
                    Toggle(reason, isOn: Binding(get: { dropReason == reason }, set: { dropReason = $0 ? reason : nil }))
                        .toggleStyle(.button)
                        .buttonBorderShape(.capsule)
                }
            }
            TextField("In your words (optional)", text: $draft)
                .textFieldStyle(.roundedBorder)
            HStack {
                Button("Drop change", role: .destructive) {
                    store.decide(.drop(reason: noteText(chip: dropReason)), for: change.id)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .keyboardShortcut(.defaultAction)
                Button("Cancel") { reset() }
                    .keyboardShortcut(.cancelAction)
            }
        }
    }

    private var rewordForm: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("How should it read?").fontWeight(.semibold)
            TextField("Say it however; Claude rewrites it and puts it back in the queue", text: $draft, axis: .vertical)
                .lineLimit(2...5)
                .textFieldStyle(.roundedBorder)
            HStack {
                Button("Send to Claude") { store.decide(.reword(note: noteText(chip: nil)), for: change.id) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                Button("Cancel") { reset() }
                    .keyboardShortcut(.cancelAction)
            }
        }
    }

    private func noteText(chip: String?) -> String {
        let typed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        return typed.isEmpty ? (chip ?? "") : typed
    }

    private func reset() {
        mode = .choosing
        dropReason = nil
        draft = ""
    }
}

struct MergeSheet: View {
    let store: ReviewStore
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if store.isMerged {
                Text("Live.").font(.title2.weight(.semibold))
                Text("\(store.goingLiveCount) changes are on main. Every Claude picks them up within a minute. Dropped ones are gone from the queue, with your reasons kept.")
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("Start over (prototype)") { store.startOver() }
                    Spacer()
                    Button("Done", action: close)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                }
            } else {
                Text("Make these live for every Claude?").font(.title2.weight(.semibold))
                HStack(spacing: 10) {
                    tally(store.goingLiveCount, "go live", .moss)
                    tally(store.droppedCount, "dropped", .red)
                    tally(store.rewordCount, "being reworded", .blue)
                }
                if store.undecidedCount > 0 {
                    Label("\(store.undecidedCount) you haven't looked at will go live as written.", systemImage: "eye.slash")
                        .foregroundStyle(.orange)
                }
                if store.hasConflict {
                    Label("Blocked until Claude fixes the clash with what's live.", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
                Text("Reworded changes wait for your next review. You'll confirm once more in the Allow prompt.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Spacer()
                    Button("Not yet", action: close)
                        .keyboardShortcut(.cancelAction)
                    Button("Merge") { store.merge() }
                        .buttonStyle(.borderedProminent)
                        .disabled(store.hasConflict)
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(24)
        .frame(width: 460)
        .tint(.moss)
    }

    private func tally(_ count: Int, _ label: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(count)").font(.title.weight(.semibold)).foregroundStyle(color)
            Text(label).foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
    }
}
