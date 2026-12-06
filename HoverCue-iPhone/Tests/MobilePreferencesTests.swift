import Foundation
import XCTest
@testable import HoverCue

final class MobilePreferencesTests: XCTestCase {
    func testLanguageParityAndLocalizationFiles() throws {
        XCTAssertEqual(AppLanguage.allCases.map(\.rawValue), ["en", "zh-Hans", "zh-Hant", "de", "es", "fr", "it", "ja", "ko", "pt"])
        XCTAssertEqual(CaptionLanguage.allCases.map(\.languageCode), ["en", "zh", "de", "es", "fr", "it", "ja", "ko", "pt"])
        XCTAssertEqual(ChineseScript.allCases.map(\.translationIdentifier), ["zh-Hans", "zh-Hant"])
        for language in AppLanguage.allCases where language != .english {
            XCTAssertNotNil(Bundle.main.path(forResource: language.rawValue, ofType: "lproj"))
            for key in ["Live captions", "AI summaries and history", "Use device microphone", "Add term", "Back to latest"] {
                XCTAssertNotEqual(language.localized(key), key, language.rawValue)
            }
        }
    }

    func testDirectionAndScriptKeepTermsSeparateAcrossLaunches() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var preferences = MobilePreferences(appLanguage: .french)
        preferences.termDraft = .init(keptTerms: "SCADA", fixedTranslations: "renewable energy → 可再生能源")
        preferences.targetScript = .traditional
        XCTAssertTrue(preferences.termDraft.parsed.rules.isEmpty)
        preferences.termDraft = .init(fixedTranslations: "renewable energy → 再生能源")
        preferences.save(to: defaults)
        var saved = MobilePreferences.load(from: defaults)
        XCTAssertEqual(saved.appLanguage, .french)
        XCTAssertEqual(saved.termDraft.parsed.rules.first?.translation, "再生能源")
        saved.targetScript = .simplified
        XCTAssertEqual(saved.termDraft.parsed.rules.first?.translation, "可再生能源")
        saved.swapLanguages()
        XCTAssertEqual(saved.sourceCode, "zh-Hans")
        XCTAssertEqual(saved.targetCode, "en")
        XCTAssertTrue(saved.termDraft.parsed.rules.isEmpty)
    }

    @MainActor
    func testMobileExportRequiresAnExistingConsentedSessionAndCleansStaging() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranslationHistoryStore(url: directory.appendingPathComponent("history.sqlite"), digestGenerator: nil)
        XCTAssertFalse(store.enabled)
        store.beginSession(source: "en", target: "zh-Hans", generation: 1)
        let work = TranslationWorkItem(segmentID: "fixture", sequence: 0, text: "Test transcript.", generation: 1)
        store.record(work)
        store.finishSession()
        await store.flush()
        XCTAssertTrue(store.sessions.isEmpty)

        store.enable()
        store.beginSession(source: "en", target: "zh-Hans", generation: 1)
        store.record(work)
        store.complete(work, translation: "测试文字。")
        store.disable()
        store.record(.init(segmentID: "late", sequence: 1, text: "Must not be recorded.", generation: 1))
        await store.flush()
        let saved = try XCTUnwrap(store.sessions.first)
        XCTAssertEqual(saved.entryCount, 1)
        let file = try await store.prepareExport(saved, language: .english)
        defer { if store.exporting { store.finishExport(file) } }
        let exported = try String(contentsOf: file, encoding: .utf8)
        XCTAssertTrue(exported.contains("Test transcript."))
        XCTAssertTrue(exported.contains("测试文字。"))
        XCTAssertFalse(exported.contains("Must not be recorded."))
        store.finishExport(file)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        XCTAssertFalse(store.exporting)
    }

    @MainActor
    func testStoppingImmediatelyDiscardsLateCallbacks() async throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = TranslationHistoryStore(digestGenerator: nil)
        let model = MobileModel(defaults: defaults, history: store, fixtureMode: true)
        await model.refreshResources()
        model.chooseMicrophoneAndStart()
        XCTAssertEqual(model.phase, .starting)
        model.stop()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(model.phase, .idle)
        XCTAssertTrue(model.segments.isEmpty)
        XCTAssertTrue(model.interim.isEmpty)
        XCTAssertFalse(store.enabled)
    }

    @MainActor
    func testBackgroundKeepsOnlyActiveHeadphoneInterpretationRunning() async throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = MobileModel(defaults: defaults, history: TranslationHistoryStore(digestGenerator: nil), fixtureMode: true)
        await model.refreshResources()
        model.setInterpretation(true)
        model.chooseMicrophoneAndStart()
        let deadline = ContinuousClock.now.advanced(by: .seconds(2))
        while model.phase == .starting, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertEqual(model.phase, .live)

        model.setInBackground(true)
        XCTAssertEqual(model.phase, .live)

        model.setInterpretation(false)
        XCTAssertEqual(model.phase, .stopping)
    }

    @MainActor
    func testSwitchingLanguagesInvalidatesThePreviousReadinessCheck() async throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = MobileModel(defaults: defaults, history: TranslationHistoryStore(digestGenerator: nil), fixtureMode: true)
        await model.refreshResources()
        XCTAssertTrue(model.resourcesReady)
        model.preferences.target = .japanese
        XCTAssertFalse(model.resourcesReady)
        model.chooseMicrophoneAndStart()
        XCTAssertEqual(model.phase, .idle)
        await model.refreshResources()
        XCTAssertTrue(model.resourcesReady)
    }

}
