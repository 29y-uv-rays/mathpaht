import XCTest

final class MathPathUITests: XCTestCase {
    func testLaunch() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.wait(forState: .runningForeground, timeout: 5))
    }
    
    func testTabNavigation() {
        let app = XCUIApplication()
        app.launch()
        app.tabBars.buttons["Path"].tap()
        app.tabBars.buttons["Tutor"].tap()
        app.tabBars.buttons["Profile"].tap()
        app.tabBars.buttons["Settings"].tap()
    }
}
