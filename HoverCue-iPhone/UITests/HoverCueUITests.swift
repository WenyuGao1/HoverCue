import XCTest

@MainActor
final class HoverCueUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testCaptionSessionAndCompactControls() {
        let app = launch()
        let start = app.buttons["captions.start"]
        XCTAssertTrue(start.isHittable)
        start.tap()
        let microphone = app.buttons["choose.microphone"].firstMatch
        XCTAssertTrue(microphone.waitForExistence(timeout: 5))
        microphone.tap()
        let stop = app.buttons["captions.stop"]
        XCTAssertTrue(stop.waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["十点在会议室门口集合。"].waitForExistence(timeout: 10))
        capture("Live-captions", app)
        let interpretation = app.descendants(matching: .any).matching(identifier: "captions.interpretation").firstMatch
        XCTAssertTrue(interpretation.isHittable)
        interpretation.tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "On"), object: interpretation)], timeout: 4), .completed)
        interpretation.tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "Off"), object: interpretation)], timeout: 4), .completed)

        let feed = app.scrollViews["captions.feed"]
        XCTAssertTrue(feed.exists)
        XCTAssertLessThanOrEqual(feed.frame.maxY, interpretation.frame.minY + 1)
        let latest = app.buttons["captions.backToLatest"]
        let first = feed.staticTexts["The rehearsal has moved to Friday."]
        if first.exists && feed.frame.contains(first.frame) {
            XCTAssertFalse(latest.exists)
        } else {
            feed.swipeDown()
            XCTAssertTrue(latest.waitForExistence(timeout: 5))
            XCTAssertTrue(latest.isHittable && stop.isHittable)
            XCTAssertLessThanOrEqual(latest.frame.maxY, interpretation.frame.minY + 1)
            capture("Caption-review", app)
            latest.tap()
            XCTAssertTrue(latest.waitForNonExistence(timeout: 5))
        }
        XCTAssertTrue(stop.isHittable)
        stop.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["十点在会议室门口集合。"].exists)
    }

    func testSettingsAndTerminology() {
        let app = launch()
        openSettings(app)
        capture("Settings", app)
        app.buttons["settings.terms"].tap()
        let add = app.buttons["terms.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        let source = app.textFields["terms.source"]
        XCTAssertTrue(source.waitForExistence(timeout: 5))
        source.tap()
        source.typeText("SCADA")
        let save = app.buttons["terms.save"]
        if !save.isHittable { app.swipeUp() }
        XCTAssertTrue(save.isHittable)
        save.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "SCADA")).firstMatch.waitForExistence(timeout: 5))
        back(app)
        app.buttons["settings.appearance"].tap()
        XCTAssertTrue(app.sliders["appearance.original.size"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.sliders["appearance.translation.size"].exists)
        app.sliders["appearance.original.size"].adjust(toNormalizedSliderPosition: 0.6)
        back(app)
        app.buttons["settings.language"].tap()
        let french = app.buttons["appLanguage.fr"]
        XCTAssertTrue(french.waitForExistence(timeout: 5))
        french.tap()
        XCTAssertTrue(app.staticTexts["Langue de l’app"].exists
                      || app.staticTexts["page.title"].label != "App language")
        let english = app.buttons["appLanguage.en"]
        english.tap()
        back(app)
        app.buttons["settings.voice"].tap()
        XCTAssertTrue(app.staticTexts["Reading and voice"].waitForExistence(timeout: 5))
        back(app)
        app.buttons["settings.resources"].tap()
        XCTAssertTrue(app.staticTexts["Offline languages"].waitForExistence(timeout: 5))
    }

    func testHistoryConsentSummaryAndDelete() {
        let app = launch()
        openSettings(app)
        app.buttons["settings.history"].tap()
        let recording = app.switches["history.recording"]
        XCTAssertTrue(recording.waitForExistence(timeout: 5))
        XCTAssertEqual(recording.value as? String, "0")
        recording.tap()
        app.alerts.buttons["Cancel"].firstMatch.tap()
        XCTAssertEqual(recording.value as? String, "0")
        recording.tap()
        app.alerts.buttons["Everyone informed and agreed — enable"].firstMatch.tap()
        XCTAssertEqual(recording.value as? String, "1")
        back(app)
        showSection("drawer.captions", in: app)
        app.buttons["captions.start"].tap()
        app.buttons["choose.microphone"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["十点在会议室门口集合。"].waitForExistence(timeout: 10))
        app.buttons["captions.stop"].tap()
        openSettings(app)
        app.buttons["settings.history"].tap()
        app.buttons["history.sessions"].tap()
        let session = app.buttons["history.savedSession"].firstMatch
        XCTAssertTrue(session.waitForExistence(timeout: 8))
        session.tap()
        XCTAssertTrue(app.staticTexts["Friday rehearsal"].waitForExistence(timeout: 8))
        let options = app.buttons["history.actions"]
        XCTAssertTrue(options.isHittable)
        capture("Bilingual-summary", app)
        options.tap()
        XCTAssertTrue(app.buttons["history.export"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["history.delete"].firstMatch.tap()
        app.alerts.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(options.isHittable)
        options.tap()
        app.buttons["history.delete"].firstMatch.tap()
        app.alerts.buttons["Delete"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["No translation history"].waitForExistence(timeout: 8))
    }

    func testLargeTextKeepsPrimaryControlsAccessible() {
        let app = launch(extra: ["--ui-large-text"])
        XCTAssertTrue(app.buttons["captions.start"].isHittable)
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "captions.interpretation").firstMatch.isHittable)
        openSettings(app)
        let appearance = app.buttons["settings.appearance"]
        for _ in 0..<5 where !appearance.isHittable { app.swipeUp() }
        XCTAssertTrue(appearance.isHittable)
        appearance.tap()
        let original = app.sliders["appearance.original.size"]
        let color = app.buttons["appearance.original.color"].firstMatch
        XCTAssertTrue(original.waitForExistence(timeout: 5))
        XCTAssertTrue(color.exists)
        XCTAssertLessThanOrEqual(original.frame.maxY, color.frame.minY + 1)
        let translated = app.sliders["appearance.translation.size"]
        for _ in 0..<5 where !translated.isHittable { app.swipeUp() }
        XCTAssertTrue(translated.isHittable)
        capture("Large-text-appearance", app)
    }

    private func capture(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func launch(extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"] + extra
        app.launch()
        let navigation = app.buttons.matching(NSPredicate(
            format: "identifier IN %@", ["drawer.open", "drawer.captions"]
        )).firstMatch
        XCTAssertTrue(navigation.waitForExistence(timeout: 10))
        return app
    }

    private func openSettings(_ app: XCUIApplication) {
        showSection("drawer.settings", in: app)
    }

    private func showSection(_ identifier: String, in app: XCUIApplication) {
        let drawer = app.buttons["drawer.open"]
        if drawer.exists { drawer.tap() }
        let section = app.buttons[identifier]
        XCTAssertTrue(section.waitForExistence(timeout: 5))
        XCTAssertTrue(section.isHittable)
        section.tap()
        XCTAssertTrue(app.buttons["drawer.close"].waitForNonExistence(timeout: 5))
    }

    private func back(_ app: XCUIApplication) {
        let back = app.navigationBars.firstMatch.buttons.firstMatch
        XCTAssertTrue(back.isHittable)
        back.tap()
    }
}
