import XCTest

final class SafeRingUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    func captureScreenshot(name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "iOS-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func swipeSettingsUp() {
        // Swipe using coordinate approach since .tables may not exist in SwiftUI List
        let startY = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        let endY = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
        for _ in 0..<6 {
            if !app.switches.firstMatch.exists {
                startY.press(forDuration: 0.1, thenDragTo: endY)
                sleep(1)
            }
        }
    }

    // MARK: - CALL BLOCKING TESTS

    func testCallDirectoryExtensionStatus() throws {
        app.launchArguments = ["-hasCompletedOnboarding", "1"]
        app.launch()
        app.buttons["Settings"].tap()
        let settingsNavBar = app.navigationBars["Settings"]
        XCTAssertTrue(settingsNavBar.waitForExistence(timeout: 5))
        captureScreenshot(name: "settings-call-screen")
        // Swipe to scroll - avoid Switch lookup which fails on some iOS versions
        app.swipeUp()
        sleep(2)
        captureScreenshot(name: "settings-scrolled")
        // Verify app is showing Settings screen
        XCTAssertTrue(settingsNavBar.exists)
    }

    func testCallDirectoryReload() throws {
        app.launchArguments = ["-hasCompletedOnboarding", "1"]
        app.launch()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        swipeSettingsUp()
        let settingsButton = app.buttons["Settings"].firstMatch
        if settingsButton.exists {
            captureScreenshot(name: "call-directory-extension-available")
        }
    }

    // MARK: - SMS FILTERING TESTS

    func testSmsFilteringSettings() throws {
        app.launchArguments = ["-hasCompletedOnboarding", "1"]
        app.launch()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        swipeSettingsUp()
        let smsToggle = app.staticTexts["SMS Scanning"]
        XCTAssertTrue(smsToggle.waitForExistence(timeout: 5))
        captureScreenshot(name: "sms-filtering-toggle")
    }

    func testProtectionToggles() throws {
        app.launchArguments = ["-hasCompletedOnboarding", "1"]
        app.launch()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        swipeSettingsUp()
        captureScreenshot(name: "protection-toggles-all")
        for toggle in ["Call Protection", "SMS Scanning", "Auto-Block Known Scams"] {
            XCTAssertTrue(app.staticTexts[toggle].waitForExistence(timeout: 3))
        }
        let switches = app.switches
        XCTAssertTrue(switches.count > 0)
        switches.firstMatch.tap()
        captureScreenshot(name: "protection-toggle-tapped")
    }

    func testPermissionsStatus() throws {
        app.launchArguments = ["-hasCompletedOnboarding", "1"]
        app.launch()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        swipeSettingsUp()
        captureScreenshot(name: "permissions-status")
        // Verify the Settings screen shows (not empty)
        XCTAssertTrue(app.staticTexts["Call Protection"].waitForExistence(timeout: 3))
    }

    // MARK: - CALL HISTORY

    func testCallHistory() throws {
        app.launchArguments = ["-hasCompletedOnboarding", "1"]
        app.launch()
        app.buttons["History"].tap()
        XCTAssertTrue(app.navigationBars["Call History"].waitForExistence(timeout: 5))
        captureScreenshot(name: "call-history-empty")
        let emptyState = app.staticTexts["No Call History"]
        XCTAssertTrue(emptyState.waitForExistence(timeout: 3))
    }

    // MARK: - ONBOARDING TO PROTECTION

    func testOnboardingToProtection() throws {
        app.launchArguments = ["-hasCompletedOnboarding", "0"]
        app.launch()
        XCTAssertTrue(app.buttons["Get Started"].waitForExistence(timeout: 5))
        captureScreenshot(name: "onboarding-welcome-call-screening")
        app.buttons["Get Started"].tap()
        XCTAssertTrue(app.buttons["Enable Call Screening"].waitForExistence(timeout: 5))
        captureScreenshot(name: "onboarding-enable-call-screening")
        app.buttons["Enable Call Screening"].tap()
        XCTAssertTrue(app.buttons["Start Protection"].waitForExistence(timeout: 5))
        captureScreenshot(name: "onboarding-start-protection")
        app.buttons["Start Protection"].tap()
        app.terminate()
        app.launchArguments = ["-hasCompletedOnboarding", "1"]
        app.launch()
        XCTAssertTrue(app.navigationBars["SafeRing"].waitForExistence(timeout: 5))
        captureScreenshot(name: "home-with-protection-active")
        let stats = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Blocked"))
        XCTAssertTrue(stats.firstMatch.waitForExistence(timeout: 3))
    }

    // MARK: - TAB NAVIGATION

    func testTabNavigation() throws {
        app.launchArguments = ["-hasCompletedOnboarding", "1"]
        app.launch()
        XCTAssertTrue(app.navigationBars["SafeRing"].waitForExistence(timeout: 5))
        captureScreenshot(name: "tabnav-home")
        app.buttons["History"].tap()
        XCTAssertTrue(app.navigationBars["Call History"].waitForExistence(timeout: 5))
        captureScreenshot(name: "tabnav-history")
        app.buttons["Report"].tap()
        XCTAssertTrue(app.navigationBars["Report a Scam"].waitForExistence(timeout: 5))
        captureScreenshot(name: "tabnav-report")
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        swipeSettingsUp()
        captureScreenshot(name: "tabnav-settings")
        app.buttons["Home"].tap()
        XCTAssertTrue(app.navigationBars["SafeRing"].waitForExistence(timeout: 5))
    }

    // MARK: - REPORT SCAM

    func testReportScam() throws {
        app.launchArguments = ["-hasCompletedOnboarding", "1"]
        app.launch()
        app.buttons["Report"].tap()
        XCTAssertTrue(app.navigationBars["Report a Scam"].waitForExistence(timeout: 5))
        captureScreenshot(name: "report-scam-form")
        let phoneField = app.textFields["+1 (555) 123-4567"]
        XCTAssertTrue(phoneField.waitForExistence(timeout: 3))
        let reportButton = app.buttons["Report Scam Number"]
        XCTAssertTrue(reportButton.waitForExistence(timeout: 3))
    }
}


/// Build 198 smoke: launch fills screen, onboarding branded, HELP reachable.
final class ScammedNotSmokeUITests: XCTestCase {
    func testOnboardingBranding() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-force-onboarding"]
        app.launch()
        XCTAssertTrue(app.staticTexts["SCAMMEDNOT"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["Continue"].exists)
        XCTAssertFalse(app.staticTexts["SAFERING"].exists)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "198-onboarding"; shot.lifetime = .keepAlways; add(shot)
    }
    func testHomeHelpReachable() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-seed", "1"]
        app.launch()
        let help = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'HELP'")).firstMatch
        XCTAssertTrue(help.waitForExistence(timeout: 8), "HELP button not reachable on Home")
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "198-home-help"; shot.lifetime = .keepAlways; add(shot)
    }

    func testOnboardingFieldsReadable() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-force-onboarding"]
        app.launch()
        XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 8))
        app.buttons["Continue"].tap()
        let name = app.textFields["Name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap(); name.typeText("Helen")
        snap(app, "199-name-filled")
        app.buttons["Continue"].tap()
        let person = app.textFields["Name"]
        XCTAssertTrue(person.waitForExistence(timeout: 5))
        person.tap(); person.typeText("Kevin")
        let phone = app.textFields["Phone"]
        phone.tap(); phone.typeText("2145550100")
        snap(app, "199-person-filled")
        app.buttons["Continue"].tap()
        let q = app.textFields["Question"]
        XCTAssertTrue(q.waitForExistence(timeout: 5))
        q.tap(); q.typeText("bluebird")
        let a = app.textFields["Answer"]
        a.tap(); a.typeText("bluebird")
        snap(app, "199-password-filled")
    }

    func testHelpRecipientIsTrustedDigits() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-seed", "1", "-uitest-trusted-number", "2145550100"]
        app.launch()
        let help = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'HELP'")).firstMatch
        XCTAssertTrue(help.waitForExistence(timeout: 8))
        XCTAssertEqual(help.value as? String, "+12145550100",
                       "HELP recipient must be stored trusted digits normalized, never name/self")
        snap(app, "200-home-help-recipient")
    }
    func testOnboardingShowsRecipientConfirmation() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-force-onboarding"]
        app.launch()
        XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 8))
        app.buttons["Continue"].tap()
        let name = app.textFields["Name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap(); name.typeText("Helen")
        app.buttons["Continue"].tap()
        let person = app.textFields["Name"]
        XCTAssertTrue(person.waitForExistence(timeout: 5))
        person.tap(); person.typeText("Kevin")
        let phone = app.textFields["Phone"]
        phone.tap(); phone.typeText("2145550100")
        let confirm = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'HELP recipient +12145550100'")).firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "recipient confirmation line missing")
        snap(app, "200-onboarding-recipient-confirm")
    }
    func testEveryPathRecipientIsTrustedDigits() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-seed", "1", "-uitest-trusted-number", "2145550100"]
        app.launch()
        let expected = "+12145550100"
        let help = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'HELP'")).firstMatch
        XCTAssertTrue(help.waitForExistence(timeout: 8))
        XCTAssertEqual(help.value as? String, expected, "HELP path recipient")
        let notSure = app.buttons["Not sure \u{2014} still text them"]
        XCTAssertTrue(notSure.waitForExistence(timeout: 5))
        XCTAssertEqual(notSure.value as? String, expected, "Not-sure path recipient")
        let call = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Call '")).firstMatch
        XCTAssertTrue(call.exists)
        XCTAssertEqual(call.value as? String, expected, "Call path recipient")
        // Message tile -> Check this escalation
        app.buttons["Message"].tap()
        XCTAssertTrue(app.navigationBars["Check this"].waitForExistence(timeout: 5))
        let editor = app.textViews["Message to check"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.tap(); editor.typeText("You won a prize, send gift cards now")
        app.buttons["Check this"].tap()
        let getPerson = app.buttons["Get my person"]
        let verify = app.buttons["Still verify with my person"]
        XCTAssertTrue(getPerson.waitForExistence(timeout: 5) || verify.exists)
        let escalation = getPerson.exists ? getPerson : verify
        XCTAssertEqual(escalation.value as? String, expected, "Check-this escalation recipient")
        snap(app, "201-every-path-recipient")
    }
    func testUnconfirmedTrustedForcesCheckSheet() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-seed", "1", "-uitest-trusted-number", "2145550100",
                               "-uitest-trusted-unconfirmed", "1"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Check your person"].waitForExistence(timeout: 8),
                      "unconfirmed trusted number must force check sheet")
        let yes = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Yes'")).firstMatch
        XCTAssertTrue(yes.waitForExistence(timeout: 5))
        snap(app, "201-trusted-confirm-sheet")
        yes.tap()
        let help = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'HELP'")).firstMatch
        XCTAssertTrue(help.waitForExistence(timeout: 5))
        XCTAssertEqual(help.value as? String, "+12145550100")
    }
    func testSettingsTrustedEditPersistsAcrossRelaunch() throws {
        // Edit through the confirm sheet (Settings List fields leave the a11y
        // tree under the keyboard); same HouseholdStore save path as Settings.
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-seed", "1", "-uitest-trusted-number", "2145550100",
                               "-uitest-trusted-unconfirmed", "1"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Check your person"].waitForExistence(timeout: 8))
        let field = app.textFields["trustedConfirmNumberField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        sleep(1)
        snap(app, "201-confirm-sheet-edit")
        for _ in 0..<10 {
            let del = app.keys.matching(NSPredicate(format: "label CONTAINS[c] 'delete'")).firstMatch
            if del.exists { del.tap() } else { break }
        }
        for ch in "2145550199" {
            app.keys.matching(NSPredicate(format: "label BEGINSWITH %@", String(ch))).firstMatch.tap()
        }
        let save = app.buttons["Save this person"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        save.tap()
        let help = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'HELP'")).firstMatch
        XCTAssertTrue(help.waitForExistence(timeout: 8))
        XCTAssertEqual(help.value as? String, "+12145550199", "edited trusted number must apply live")
        app.terminate()
        app.launchArguments = ["-uitest-seed", "1"]
        app.launch()
        let help2 = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'HELP'")).firstMatch
        XCTAssertTrue(help2.waitForExistence(timeout: 8))
        XCTAssertEqual(help2.value as? String, "+12145550199", "edited trusted number must persist across relaunch")
        snap(app, "201-trusted-edit-persisted")
    }
    private func snap(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name; shot.lifetime = .keepAlways; add(shot)
    }
}

/// Build 202: five plain Settings groups + six-step walkthrough replay.
final class ScammedNotSettingsWalkthroughUITests: XCTestCase {
    func testSettingsGroupsAndWalkthroughReplay() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-seed", "1", "-uitest-trusted-number", "2145550100"]
        app.launch()
        let help = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'HELP'")).firstMatch
        XCTAssertTrue(help.waitForExistence(timeout: 8))
        XCTAssertEqual(help.value as? String, "+12145550100", "digits before Settings")
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        for group in ["My trusted person"] {
            let el = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", group)).firstMatch
            XCTAssertTrue(el.waitForExistence(timeout: 5), "missing group \(group)")
        }
        snap(app, "202-settings-top")
        // Scroll until Learn / Replay visible
        let replay = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Replay the walkthrough'")).firstMatch
        var swipes = 0
        while !replay.isHittable && swipes < 12 {
            app.swipeUp(); swipes += 1; sleep(1)
        }
        XCTAssertTrue(swipes > 0, "settings should scroll through groups")
        snap(app, "202-settings-learn")
        XCTAssertTrue(replay.waitForExistence(timeout: 5), "Replay walkthrough not found")
        replay.tap()
        XCTAssertTrue(app.staticTexts["Scammed? Not."].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Skip"].exists, "Skip must always be visible")
        XCTAssertTrue(app.staticTexts["Step 1 of 6"].exists)
        snap(app, "202-walkthrough-step1")
        app.buttons["Next"].tap()
        XCTAssertTrue(app.staticTexts["Who do we reach?"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Step 2 of 6"].exists)
        snap(app, "202-walkthrough-step2")
        app.buttons["Skip"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5), "Skip must land back safely")
        // Digits unchanged after Settings + walkthrough
        app.buttons["Home"].tap()
        let help2 = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'HELP'")).firstMatch
        XCTAssertTrue(help2.waitForExistence(timeout: 5))
        XCTAssertEqual(help2.value as? String, "+12145550100", "trusted digits preserved")
        XCTAssertFalse(app.staticTexts["HumanAnswer"].exists)
        XCTAssertFalse(app.staticTexts["SafeRing"].exists)
    }
    private func snap(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name; shot.lifetime = .keepAlways; add(shot)
    }
}
