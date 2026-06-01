import XCTest

final class SuncastUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// Free user: onboarding → home renders with real light times → Pro feature is gated by paywall.
    func testFreeFlowAndGating() {
        let app = XCUIApplication()
        app.launchArguments += ["--reset"]
        app.launch()

        let go = app.buttons["getStarted"]
        XCTAssertTrue(go.waitForExistence(timeout: 12), "Onboarding renders")
        go.tap()

        XCTAssertTrue(app.staticTexts["Today's light"].waitForExistence(timeout: 8), "Home renders")

        // Tapping a Pro feature (moon) shows the paywall for a free user
        app.buttons["openMoon"].tap()
        XCTAssertTrue(app.buttons["purchasePro"].waitForExistence(timeout: 6), "Free user is gated behind the paywall")
    }

    /// Pro user (debug unlock): moon planner opens directly instead of the paywall.
    func testProUnlockedOpensMoon() {
        let app = XCUIApplication()
        app.launchArguments += ["--reset", "--uitestPro"]
        app.launch()

        app.buttons["getStarted"].tap()
        XCTAssertTrue(app.staticTexts["Today's light"].waitForExistence(timeout: 8))

        app.buttons["openMoon"].tap()
        XCTAssertTrue(app.staticTexts["Moon"].waitForExistence(timeout: 6), "Pro user opens the moon planner")
        XCTAssertFalse(app.buttons["purchasePro"].exists, "No paywall for Pro user")
    }
}
