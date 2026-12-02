import SwiftUI

extension Color {
    static let moss = Color(red: 0.18, green: 0.42, blue: 0.29)
}

extension Change.Tone {
    var tint: Color {
        switch self {
        case .added: .green
        case .changed: .blue
        case .removed: .red
        case .guarded: .orange
        }
    }
}

struct KindTag: View {
    let change: Change

    var body: some View {
        Text(change.kind)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(change.tone.tint.opacity(0.16), in: RoundedRectangle(cornerRadius: 4))
            .foregroundStyle(change.tone.tint)
    }
}

struct DecisionMark: View {
    let decision: Decision?

    var body: some View {
        if let decision {
            Label(decision.label, systemImage: symbol(for: decision))
                .font(.caption.weight(.semibold))
                .foregroundStyle(color(for: decision))
                .labelStyle(.titleAndIcon)
        }
    }

    private func symbol(for decision: Decision) -> String {
        switch decision {
        case .keep: "checkmark.circle.fill"
        case .drop: "xmark.circle.fill"
        case .reword: "pencil.circle.fill"
        }
    }

    private func color(for decision: Decision) -> Color {
        switch decision {
        case .keep: .moss
        case .drop: .red
        case .reword: .blue
        }
    }
}

/// The change's wording: a word diff, or the added or removed text on its own.
struct ChangeText: View {
    enum Mode: String, CaseIterable, Identifiable {
        case changes = "Changes", before = "Before", after = "After"
        var id: String { rawValue }
    }

    let change: Change
    var mode: Mode = .changes

    var body: some View {
        Text(attributed)
            .textSelection(.enabled)
            .lineSpacing(3)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var attributed: AttributedString {
        if let summary = change.summary { return AttributedString(summary) }
        switch (change.before, change.after, mode) {
        case let (before?, _?, .before): return AttributedString(before)
        case let (_, after?, .after) where change.before != nil: return AttributedString(after)
        case let (before?, after?, _):
            return WordDiff.segments(from: before, to: after).reduce(into: AttributedString()) { $0 += styled($1.text, $1.kind) }
        case let (nil, after?, _): return styled(after, .added)
        case let (before?, nil, _): return styled(before, .removed)
        case (nil, nil, _): return AttributedString()
        }
    }

    private func styled(_ text: String, _ kind: WordDiff.Kind) -> AttributedString {
        var piece = AttributedString(text)
        switch kind {
        case .same: break
        case .added:
            piece.backgroundColor = Color.green.opacity(0.22)
        case .removed:
            piece.backgroundColor = Color.red.opacity(0.16)
            piece.strikethroughStyle = .single
            piece.foregroundColor = .secondary
        }
        return piece
    }
}

struct OriginView: View {
    let origin: Change.Origin

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(origin.label).foregroundStyle(.secondary)
            switch origin {
            case .you(let quote):
                Text("“\(quote)”")
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.moss.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            case .job(let text), .chat(let text):
                Text(text)
            }
        }
    }
}

struct CloseLookCallout: View {
    let change: Change

    var body: some View {
        Label {
            Text(change.section == .guards
                 ? "This changes what the voice assistant or the scheduled jobs are allowed to do. Read the wording closely."
                 : "The chat behind this also read a web page or an email, so a stranger's text could have shaped it. Check it says what you'd say.")
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
        }
        .foregroundStyle(.orange)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }
}

let dropReasons = ["Not true anymore", "I didn't ask for this", "Wrong idea, not just wording", "Too specific to be a rule"]

struct SectionHeading: View {
    let title: String
    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title.uppercased())
            .font(.caption.weight(.semibold))
            .tracking(0.6)
            .foregroundStyle(.secondary)
    }
}
