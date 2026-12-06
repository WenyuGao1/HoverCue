import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct HistorySettingsPage: View {
    @EnvironmentObject private var model: MobileModel
    @ObservedObject var history: TranslationHistoryStore
    let open: (MobileRoute) -> Void
    @State private var confirming = false

    var body: some View {
        MobilePage("AI summaries and history") {
            MobileNote(model.l("When history is enabled, titles and bilingual summaries are created automatically on this device after captions stop, when Apple Intelligence is available."))
            MobileGroup("Local text history") {
                Toggle(model.l("Save translation history"), isOn: Binding(
                    get: { history.enabled },
                    set: { if $0 { confirming = true } else { history.disable() } }
                ))
                .frame(minHeight: 44)
                .accessibilityIdentifier("history.recording")
                .disabled(history.managing)
                Divider()
                MobileNote(model.l("Off by default on every app launch. Turning it off keeps existing history; audio is never saved."))
                if let message = history.messageKey {
                    MobileNote(model.l(message))
                }
            }
            MobileGroup("AI summary") {
                MobileChoiceMenu(title: model.l("Default summary detail"), selection: $model.preferences.summaryLevel,
                                 choices: HistorySummaryLevel.allCases.map { .init(value: $0, title: model.l($0.titleKey)) })
                .accessibilityIdentifier("history.defaultDetail")
                MobileNote(model.l(model.preferences.summaryLevel.descriptionKey))
                MobileNote(model.l("Applies to new sessions. Each saved session can use a different summary detail."))
            }
            Button { open(.sessions) } label: {
                MobileRow(model.l("Saved sessions"), value: history.sessions.filter { $0.endedAt != nil }.count.formatted(), icon: "chevron.right")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("history.sessions")
        }
        .alert(model.l("Enable translation history?"), isPresented: $confirming) {
            Button(model.l("Cancel"), role: .cancel) {}
            Button(model.l("Everyone informed and agreed — enable")) { model.enableHistory() }
        } message: {
            Text(model.l("Confirm that everyone involved knows and agrees to local text recording, AI summaries and export. Only new stable sentences will be saved. Audio is never saved."))
        }
    }
}

struct SessionListPage: View {
    @EnvironmentObject private var model: MobileModel
    @ObservedObject var history: TranslationHistoryStore
    let open: (MobileRoute) -> Void
    @State private var confirmingClear = false

    private var finished: [HistorySession] { history.sessions.filter { $0.endedAt != nil } }

    var body: some View {
        MobilePage("Saved sessions") {
            if finished.isEmpty {
                MobileNote(model.l("No translation history"))
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(finished) { session in
                        Button { open(.session(session.id)) } label: {
                            MobileRow(session.stableTitle.isEmpty ? session.pair(in: model.preferences.appLanguage) : session.stableTitle,
                                      value: session.startedAt.formatted(.dateTime.month().day().hour().minute().locale(model.preferences.appLanguage.locale)),
                                      icon: "chevron.right")
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("history.savedSession")
                    }
                }
            }
            if !finished.isEmpty {
                Button(model.l("Clear all history"), role: .destructive) { confirmingClear = true }
                    .frame(minHeight: 44)
                    .disabled(history.managing || history.exporting)
                    .accessibilityIdentifier("history.clear")
            }
            if let message = history.messageKey { MobileNote(model.l(message)) }
        }
        .alert(model.l("Clear all history?"), isPresented: $confirmingClear) {
            Button(model.l("Cancel"), role: .cancel) {}
            Button(model.l("Delete"), role: .destructive) { Task { await history.clear() } }
        } message: {
            Text(model.l("Recording will stop and all saved sessions will be deleted. Exported files are not deleted."))
        }
    }
}

struct SessionPage: View {
    @EnvironmentObject private var model: MobileModel
    let id: String
    @ObservedObject var history: TranslationHistoryStore
    let onDeleted: () -> Void
    @State private var transcript = HistoryPage()
    @State private var offset = 0
    @State private var expanded = false
    @State private var confirmingDelete = false
    @State private var export: ExportFile?
    @State private var stagedExport: URL?
    @State private var exportTask: Task<Void, Never>?
    @State private var loadingFailed = false
    @State private var exportFailed = false

    private var selected: HistorySession? { history.sessions.first { $0.id == id && $0.endedAt != nil } }

    var body: some View {
        MobilePage(selected?.stableTitle.nilIfEmpty ?? "Saved session", localizedTitle: selected?.stableTitle.nilIfEmpty == nil) {
            if let session = selected {
                MobileNote(session.pair(in: model.preferences.appLanguage))
                MobileNote(session.startedAt.formatted(.dateTime.year().month().day().hour().minute().locale(model.preferences.appLanguage.locale)))
                summary(session)
                DisclosureGroup(isExpanded: $expanded) {
                    fullTranscript
                } label: {
                    Text(model.l("Full transcript")).font(.headline)
                        .frame(minHeight: 44, alignment: .leading)
                }
                .accessibilityIdentifier("history.transcript")
            } else {
                MobileNote(model.l("No translation history"))
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let session = selected {
                    Menu {
                        Button { exportSession(session) } label: { Label(model.l("Export TXT"), systemImage: "square.and.arrow.up") }
                            .accessibilityIdentifier("history.export")
                        Button(role: .destructive) { confirmingDelete = true } label: {
                            Label(model.l("Delete this session"), systemImage: "trash")
                        }
                        .accessibilityIdentifier("history.delete")
                    } label: { Image(systemName: "ellipsis") }
                    .accessibilityLabel(model.l("Session options"))
                    .accessibilityIdentifier("history.actions")
                    .disabled(history.managing || history.exporting || exportTask != nil)
                }
            }
        }
        .task(id: "\(expanded)-\(offset)-\(history.revision)") {
            guard expanded, selected != nil else { return }
            do {
                let page = try await history.page(sessionID: id, offset: offset)
                if !Task.isCancelled { transcript = page; loadingFailed = false }
            } catch {
                if !Task.isCancelled { transcript = .init(); loadingFailed = true }
            }
        }
        .alert(model.l("Delete this history?"), isPresented: $confirmingDelete) {
            Button(model.l("Cancel"), role: .cancel) {}
            Button(model.l("Delete"), role: .destructive) {
                Task {
                    await history.delete(sessionID: id)
                    if selected == nil { onDeleted() }
                }
            }
        } message: {
            Text(model.l("This cannot be undone. Exported files are not deleted."))
        }
        .alert(model.l("History could not be exported. Your existing file has not been replaced."), isPresented: $exportFailed) {
            Button(model.l("OK")) {}
        }
        .sheet(item: $export, onDismiss: cleanExport) { item in
            FileExportPicker(url: item.url) { export = nil }.interactiveDismissDisabled()
        }
        .onDisappear {
            exportTask?.cancel()
        }
    }

    private func summary(_ session: HistorySession) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(model.l("AI summary")).font(.headline).accessibilityAddTraits(.isHeader)
            if let displayed = session.displayedSummary {
                MobileNote(model.l("Generated with Apple Intelligence · On-device"))
                if session.digest.state != .ready {
                    MobileNote(model.l("Showing saved summary:") + " " + model.l(displayed.level?.titleKey ?? "Legacy summary"))
                }
                summaryText(displayed.digest.sourceSummary, code: session.sourceLanguage)
                Divider()
                summaryText(displayed.digest.targetSummary, code: session.targetLanguage)
                if displayed.digest.incomplete { MobileNote(model.l("Some entries are incomplete. The summary uses only available text.")) }
            }
            if session.digest.state != .ready { MobileNote(model.l(session.digest.state.messageKey)) }
            if session.digest.state == .generating { ProgressView() }
            MobileChoiceMenu(title: model.l("Summary detail"), selection: Binding<HistorySummaryLevel?>(
                get: { session.summaryLevel },
                set: { level in Task { await history.selectSummaryLevel(level, sessionID: id) } }
            ), choices: summaryChoices(for: session))
            .accessibilityIdentifier("history.summaryDetail")
            .disabled(history.managing || history.exporting)
        }
    }

    private func summaryChoices(for session: HistorySession) -> [MobileChoice<HistorySummaryLevel?>] {
        var choices = HistorySummaryLevel.allCases.map { MobileChoice<HistorySummaryLevel?>(value: $0, title: model.l($0.titleKey)) }
        if session.summaryLevel == nil || session.legacyDigest.state == .ready {
            choices.insert(.init(value: nil, title: model.l("Legacy summary")), at: 0)
        }
        return choices
    }

    private func summaryText(_ text: String, code: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            MobileNote(model.preferences.appLanguage.locale.localizedString(forIdentifier: code) ?? code)
            Text(text).textSelection(.enabled)
        }
    }

    private var fullTranscript: some View {
        VStack(alignment: .leading, spacing: 12) {
            if loadingFailed { MobileNote(model.l("History could not be opened. Existing files have been kept.")) }
            ForEach(transcript.entries) { row in
                VStack(alignment: .leading, spacing: 4) {
                    MobileNote(row.timestamp.formatted(.dateTime.hour().minute().second().locale(model.preferences.appLanguage.locale)))
                    Text(row.source).textSelection(.enabled)
                    if let translation = row.translation {
                        Text(translation).fontWeight(.medium).textSelection(.enabled)
                    } else {
                        MobileNote(model.l(row.state == .failed ? "Translation failed" : "Translation incomplete"))
                    }
                }
                Divider()
            }
            if offset > 0 || transcript.hasMore {
                ViewThatFits(in: .horizontal) {
                    HStack { pagingButtons }
                    VStack(alignment: .leading) { pagingButtons }
                }
            }
        }
        .padding(.top, 7)
    }

    @ViewBuilder private var pagingButtons: some View {
        Button(model.l("Previous page")) { offset = max(0, offset - HistoryDatabase.pageSize) }
            .disabled(offset == 0).frame(minHeight: 44)
        Button(model.l("Next page")) { offset += HistoryDatabase.pageSize }
            .disabled(!transcript.hasMore).frame(minHeight: 44)
    }

    private func exportSession(_ session: HistorySession) {
        guard exportTask == nil else { return }
        exportTask = Task {
            defer { exportTask = nil }
            do {
                let url = try await history.prepareExport(session, language: model.preferences.appLanguage)
                if Task.isCancelled { history.finishExport(url) }
                else { stagedExport = url; export = ExportFile(url: url) }
            } catch {
                if !Task.isCancelled { exportFailed = true }
            }
        }
    }

    private func cleanExport() {
        if let stagedExport { history.finishExport(stagedExport); self.stagedExport = nil }
    }
}

private struct ExportFile: Identifiable {
    let url: URL
    var id: URL { url }
}

private struct FileExportPicker: UIViewControllerRepresentable {
    let url: URL
    let onFinished: () -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let controller = UIDocumentPickerViewController(forExporting: [url], asCopy: true)
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinished: onFinished) }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onFinished: () -> Void
        init(onFinished: @escaping () -> Void) { self.onFinished = onFinished }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { onFinished() }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { onFinished() }
    }
}

private extension HistorySession {
    func pair(in language: AppLanguage) -> String {
        let locale = language.locale
        return (locale.localizedString(forIdentifier: sourceLanguage) ?? sourceLanguage)
            + " → " + (locale.localizedString(forIdentifier: targetLanguage) ?? targetLanguage)
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
