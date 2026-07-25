import XCTest

final class MathPathUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        // Signal to the app that it is running under UI tests so it can
        // skip side-effects (e.g. requesting notification permission) that
        // would otherwise block the UI.
        app.launchArguments += ["--ui-testing"]
        app.launchEnvironment["MATHPATH_UI_TESTING"] = "1"
        return app
    }

    func testLaunch() {
        let app = launchApp()
        app.launch()
        XCTAssertTrue(app.wait(forState: .runningForeground, timeout: 5))
    }

    func testTabNavigation() {
        let app = launchApp()
        app.launch()
        app.tabBars.buttons["Path"].tap()
        app.tabBars.buttons["Tutor"].tap()
        app.tabBars.buttons["Profile"].tap()
        app.tabBars.buttons["Settings"].tap()
    }
}
