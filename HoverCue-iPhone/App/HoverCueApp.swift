import SwiftUI
import Translation

@main
struct HoverCueApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model: MobileModel

    init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ui-testing") {
            let defaults = UserDefaults(suiteName: "hovercue.ui-testing")!
            defaults.removePersistentDomain(forName: "hovercue.ui-testing")
            if !ProcessInfo.processInfo.arguments.contains("--ui-system-language") {
                MobilePreferences(appLanguage: .english).save(to: defaults)
            }
            let file = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString, isDirectory: true).appendingPathComponent("History.sqlite")
            let history = TranslationHistoryStore(url: file, digestGenerator: FixtureDigest())
            _model = StateObject(wrappedValue: MobileModel(defaults: defaults, history: history, fixtureMode: true))
            return
        }
        #endif
        TranslationHistoryStore.purgeAbandonedExports()
        _model = StateObject(wrappedValue: MobileModel())
    }

    var body: some Scene {
        WindowGroup {
            rootView
                .environmentObject(model)
                .environment(\.locale, model.preferences.appLanguage.locale)
                .tint(model.preferences.theme == .system ? nil : model.preferences.theme.color)
                .translationTask(model.translationDownload) { session in
                    await model.prepareTranslation(using: session)
                }
                .task(id: model.resourceKey) { await model.refreshResources() }
                .task { await model.history.reload() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .background { model.setInBackground(true) }
                    if phase == .active {
                        model.setInBackground(false)
                        Task {
                            await model.refreshResources()
                            await model.history.refreshDigestAvailability()
                        }
                    }
                }
        }
        .windowResizability(.contentMinSize)
    }

    @ViewBuilder private var rootView: some View {
        #if DEBUG
        if model.fixtureMode, ProcessInfo.processInfo.arguments.contains("--ui-large-text") {
            HomeView().dynamicTypeSize(.accessibility2)
        } else { HomeView() }
        #else
        HomeView()
        #endif
    }
}

#if DEBUG
private actor FixtureDigest: HistoryDigestGenerating {
    func availability(for session: HistorySession) -> HistoryDigestState { .pending }

    func generate(for session: HistorySession, loadPage: HistoryPageLoader) async throws -> HistoryDigestResult {
        _ = try await loadPage(0)
        return .init(title: "Friday rehearsal",
                     sourceSummary: "Friday’s rehearsal will be held in the small meeting room on the second floor.",
                     targetSummary: "周五的彩排将在二楼小会议室举行。", incomplete: false)
    }
}
#endif
