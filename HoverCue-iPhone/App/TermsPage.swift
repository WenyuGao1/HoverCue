import SwiftUI

struct TermsPage: View {
    @EnvironmentObject private var model: MobileModel
    @State private var editing: TermEditorState?

    private var entries: [TranslationTermRule] { TermEditorState.entries(in: model.preferences.termDraft) }

    var body: some View {
        MobilePage("Terminology") {
            VStack(alignment: .leading, spacing: 5) {
                MobileNote(model.languagePair)
                MobileNote(model.l("Rules apply to this language direction when captions next start."))
            }
            group("Keep original wording", fixed: false)
            group("Specify translations", fixed: true)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { editing = TermEditorState() } label: { Image(systemName: "plus") }
                    .accessibilityLabel(model.l("Add term"))
                    .accessibilityIdentifier("terms.add")
            }
        }
        .sheet(item: $editing) { item in
            TermEditor(item: item)
        }
    }

    private func group(_ title: String, fixed: Bool) -> some View {
        MobileGroup(title) {
            let items = entries.filter { ($0.translation != nil) == fixed }
            if items.isEmpty {
                MobileNote(model.l("No rules added"))
            }
            ForEach(items, id: \.source) { rule in
                Button { editing = TermEditorState(existing: rule) } label: {
                    MobileRow(rule.source, value: rule.translation, icon: "chevron.right")
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct TermEditorState: Identifiable {
    let id = UUID()
    var existing: TranslationTermRule?

    static func entries(in draft: TranslationTermDraft) -> [TranslationTermRule] {
        let kept = TranslationTermDraft(keptTerms: draft.keptTerms).parsed.rules
        let fixed = TranslationTermDraft(fixedTranslations: draft.fixedTranslations).parsed.rules
        return kept + fixed
    }

    static func draft(_ entries: [TranslationTermRule]) -> TranslationTermDraft {
        .init(
            keptTerms: entries.compactMap { $0.translation == nil ? $0.source : nil }.joined(separator: "\n"),
            fixedTranslations: entries.compactMap { entry in
                entry.translation.map { "\(entry.source) → \($0)" }
            }.joined(separator: "\n")
        )
    }
}

private struct TermEditor: View {
    @EnvironmentObject private var model: MobileModel
    @Environment(\.dismiss) private var dismiss
    let item: TermEditorState
    @State private var source: String
    @State private var translation: String
    @State private var fixed: Bool
    @State private var invalid = false

    init(item: TermEditorState) {
        self.item = item
        _source = State(initialValue: item.existing?.source ?? "")
        _translation = State(initialValue: item.existing?.translation ?? "")
        _fixed = State(initialValue: item.existing?.translation != nil)
    }

    var body: some View {
        NavigationStack {
            Form {
                MobileChoiceMenu(title: model.l("Rule type"), selection: $fixed, choices: [
                    .init(value: false, title: model.l("Keep original wording")),
                    .init(value: true, title: model.l("Specify translations"))
                ])
                .accessibilityIdentifier("terms.type")
                TextField(model.l("Original term"), text: $source)
                    .accessibilityIdentifier("terms.source")
                if fixed {
                    TextField(model.l("Preferred translation"), text: $translation)
                        .accessibilityIdentifier("terms.translation")
                }
                if invalid {
                    Text(model.l("Check that the rule is complete and does not duplicate an existing entry."))
                        .foregroundStyle(.red)
                }
                Button(model.l("Save")) { save() }
                    .accessibilityIdentifier("terms.save")
                if let existing = item.existing {
                    Button(model.l("Delete"), role: .destructive) {
                        model.preferences.termDraft = TermEditorState.draft(
                            TermEditorState.entries(in: model.preferences.termDraft).filter { $0 != existing }
                        )
                        dismiss()
                    }
                }
            }
            .navigationTitle(model.l(item.existing == nil ? "Add term" : "Edit term"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(model.l("Cancel")) { dismiss() } } }
        }
    }

    private func save() {
        let term = source.trimmingCharacters(in: .whitespacesAndNewlines)
        let target = translation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty, !fixed || !target.isEmpty,
              !term.contains(where: \.isNewline), !target.contains(where: \.isNewline),
              !term.contains("→"), !term.contains("->") else {
            invalid = true
            return
        }
        var entries = TermEditorState.entries(in: model.preferences.termDraft).filter { $0 != item.existing }
        entries.append(.init(source: term, translation: fixed ? target : nil))
        let draft = TermEditorState.draft(entries)
        guard draft.parsed.invalidFixedLines.isEmpty, draft.parsed.invalidKeptLines.isEmpty,
              TermEditorState.entries(in: draft).count == entries.count else {
            invalid = true
            return
        }
        model.preferences.termDraft = draft.bounded
        dismiss()
    }
}
