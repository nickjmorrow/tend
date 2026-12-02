import SwiftUI

/// The iPhone review: one change at a time, decided with a thumb.
public struct CardReviewView: View {
    let store: ReviewStore
    @State private var isDropDialogShown = false
    @State private var rewordTarget: Change?
    @State private var rewordDraft = ""

    public init(store: ReviewStore) {
        self.store = store
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                progressDots
                if let change = store.nextUndecided {
                    card(for: change)
                    buttons(for: change)
                } else {
                    finished
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .background(Color(white: 0.5).opacity(0.06))
            .navigationTitle("Tend")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Text("\(min(store.decidedCount + 1, store.changes.count)) of \(store.changes.count)")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        }
        .tint(.moss)
        .sheet(item: $rewordTarget) { change in
            NavigationStack {
                Form {
                    Section("How should it read?") {
                        TextField("Say it however", text: $rewordDraft, axis: .vertical)
                            .lineLimit(3...8)
                    }
                }
                .navigationTitle(change.title)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { rewordTarget = nil } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Send") {
                            store.decide(.reword(note: rewordDraft), for: change.id)
                            rewordDraft = ""
                            rewordTarget = nil
                        }
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }

    private var progressDots: some View {
        HStack(spacing: 4) {
            ForEach(store.changes) { change in
                Capsule()
                    .fill(dotColor(for: change))
                    .frame(height: 4)
            }
        }
        .accessibilityHidden(true)
    }

    private func dotColor(for change: Change) -> Color {
        switch store.decision(for: change.id) {
        case .keep: .moss
        case .drop: .red.opacity(0.5)
        case .reword: .blue.opacity(0.5)
        case nil: change.id == store.nextUndecided?.id ? .primary : .secondary.opacity(0.25)
        }
    }

    private func card(for change: Change) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    KindTag(change: change)
                    Text(change.location).font(.caption).foregroundStyle(.secondary)
                }
                Text(change.title)
                    .font(.title2.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                if change.needsCloseLook {
                    CloseLookCallout(change: change).font(.callout)
                }
                ChangeText(change: change)
                    .padding(14)
                    .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
                OriginView(origin: change.origin).font(.callout)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(.background, in: RoundedRectangle(cornerRadius: 22))
        .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
        .id(change.id)
        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
    }

    private func buttons(for change: Change) -> some View {
        HStack(spacing: 10) {
            Button { isDropDialogShown = true } label: { Text("Drop").frame(maxWidth: .infinity, minHeight: 44) }
                .buttonStyle(.bordered)
                .tint(.red)
            Button { rewordTarget = change } label: { Text("Reword").frame(maxWidth: .infinity, minHeight: 44) }
                .buttonStyle(.bordered)
                .tint(.secondary)
            Button { withAnimation(.snappy) { store.decide(.keep, for: change.id) } } label: {
                Text("Keep").fontWeight(.semibold).frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
        }
        .controlSize(.large)
        .confirmationDialog("Why drop it?", isPresented: $isDropDialogShown, titleVisibility: .visible) {
            ForEach(dropReasons, id: \.self) { reason in
                Button(reason, role: .destructive) {
                    withAnimation(.snappy) { store.decide(.drop(reason: reason), for: change.id) }
                }
            }
        } message: {
            Text("Claude learns from this.")
        }
    }

    private var finished: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "leaf.fill").font(.largeTitle).foregroundStyle(Color.moss)
            Text("All tended.").font(.title.weight(.semibold))
            Text("\(store.goingLiveCount) go live, \(store.droppedCount) dropped, \(store.rewordCount) sent back for rewording. Merge from your Mac.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Start over (prototype)") { withAnimation { store.startOver() } }
                .padding(.top, 8)
            Spacer()
        }
        .padding()
    }
}

/// Picks the review layout for the space available: cards on a phone, the split view elsewhere.
public struct TendRootView: View {
    @State private var store = ReviewStore()
    @Environment(\.horizontalSizeClass) private var sizeClass

    public init() {}

    public var body: some View {
        if sizeClass == .compact {
            CardReviewView(store: store)
        } else {
            ReviewSplitView(store: store)
        }
    }
}
