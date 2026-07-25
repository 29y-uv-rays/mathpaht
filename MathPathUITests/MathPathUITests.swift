import XCTest

final class MathPathUITests: XCTestCase {
    private func makeApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("UITEST_DISABLE_NOTIFICATIONS")
        return app
    }
    
    func testLaunch() {
        let app = makeApp()
        app.launch()
        XCTAssertTrue(app.wait(forState: .runningForeground, timeout: 5))
    }
    
    func testTabNavigation() {
        let app = makeApp()
        app.launch()
        app.tabBars.buttons["Path"].tap()
        app.tabBars.buttons["Tutor"].tap()
        app.tabBars.buttons["Profile"].tap()
        app.tabBars.buttons["Settings"].tap()
    }
}
