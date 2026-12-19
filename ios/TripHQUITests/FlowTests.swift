import XCTest

/// Needs the dev server on :4987 with APP_PASSCODE=testdog and the rows in sample-data.sql.
final class FlowTests: XCTestCase {
    let app = XCUIApplication()

    func shot(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }

    func button(_ text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    func launch(_ base: String) {
        app.launchEnvironment["TRIPHQ_BASE_URL"] = base
        app.launch()
    }

    func testWholeFlow() {
        continueAfterFailure = false
        launch("http://localhost:4987")

        // Sign in: wrong answer, then right.
        let answer = app.secureTextFields["Answer"]
        if answer.waitForExistence(timeout: 4) {
            answer.tap(); answer.typeText("cat\n")
            XCTAssert(app.staticTexts["That answer doesn't match."].waitForExistence(timeout: 10))
            shot("1-login")
            answer.tap(); answer.typeText("testdog\n")
        }

        // Timeline.
        XCTAssert(button("UA 888").waitForExistence(timeout: 15))
        shot("2-timeline")
        XCTAssertFalse(button("Dinner with friends").exists, "past bookings start folded away")
        app.swipeUp(); shot("3-timeline-lower")
        app.swipeDown()

        // Details.
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'UA 888' AND label CONTAINS 'ABC123'")).firstMatch.tap()
        XCTAssert(button("Copy").waitForExistence(timeout: 5))
        XCTAssert(app.staticTexts["11:30"].exists && app.staticTexts["16:10"].exists, "local times at each end")
        shot("4-detail")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Add.
        button("Add booking").tap()
        let title = app.textFields.firstMatch
        XCTAssert(title.waitForExistence(timeout: 5))
        title.tap(); title.typeText("AAA test booking")
        button("Add start time").tap()
        shot("5-add")
        app.buttons["Save"].tap()
        XCTAssert(app.navigationBars["Trip HQ"].waitForExistence(timeout: 10))
        let added = button("AAA test booking")
        for _ in 0..<5 where !(added.exists && added.isHittable) { app.swipeUp() }
        XCTAssert(added.exists)

        // Edit, then delete.
        added.tap()
        app.buttons["Edit"].tap()
        XCTAssert(title.waitForExistence(timeout: 5))
        title.tap(); title.typeText(" two")
        app.buttons["Save"].tap()
        XCTAssert(app.staticTexts["AAA test booking two"].waitForExistence(timeout: 10))
        app.buttons["Edit"].tap()
        let delete = app.buttons["Delete booking"]
        for _ in 0..<8 where !(delete.exists && delete.isHittable) { app.swipeUp() }
        delete.tap()
        app.buttons["Delete"].firstMatch.tap()
        XCTAssert(app.staticTexts["This booking was deleted"].waitForExistence(timeout: 10))

        // Review queue.
        app.tabBars.buttons["Review"].tap()
        XCTAssert(button("Add to trip").waitForExistence(timeout: 5))
        shot("6-review")
        button("Add to trip").tap()
        XCTAssert(app.staticTexts["Nothing waiting"].waitForExistence(timeout: 10))
        button("Your trip confirmation").tap()
        XCTAssert(app.staticTexts["Sample email body, flight MU 5100"].waitForExistence(timeout: 10))

        // Offline: relaunch against a dead server; the saved copy must still be there.
        app.terminate()
        launch("http://localhost:9")
        XCTAssert(button("UA 888").waitForExistence(timeout: 10))
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Showing the copy saved'")).firstMatch.waitForExistence(timeout: 20))
        shot("7-offline")

        // Sign out.
        button("More").tap()
        app.buttons["Sign out"].firstMatch.tap()
        app.buttons["Sign out"].firstMatch.tap()
        XCTAssert(answer.waitForExistence(timeout: 5))
    }
}
