import XCTest

final class ChatPaginationUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func message(_ index: Int, in app: XCUIApplication) -> XCUIElement {
        let id = String(format: "chatMessage-00000000-0000-0000-0000-%012d", index * 3)
        return app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func testScrollingUpLoadsOlderMessages() {
        let app = XCUIApplication()
        app.launch()
        let scroll = app.scrollViews["chatScroll"]
        XCTAssertTrue(scroll.waitForExistence(timeout: 10))
        XCTAssertFalse(message(48, in: app).exists)
        scroll.swipeDown()
        XCTAssertTrue(message(48, in: app).waitForExistence(timeout: 5))
    }

    func testPrependingKeepsTheVisibleMessageNearItsPosition() {
        let app = XCUIApplication()
        app.launch()
        let scroll = app.scrollViews["chatScroll"]
        XCTAssertTrue(scroll.waitForExistence(timeout: 10))
        let first = message(60, in: app)
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        let originalY = first.frame.minY
        let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.35))
        let end = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.42))
        start.press(forDuration: 0.1, thenDragTo: end)
        XCTAssertTrue(message(48, in: app).waitForExistence(timeout: 5))
        XCTAssertLessThan(abs(first.frame.minY - originalY), 150)
    }

    func testScrollingDownLoadsNewerMessages() {
        let app = XCUIApplication()
        app.launch()
        let scroll = app.scrollViews["chatScroll"]
        XCTAssertTrue(scroll.waitForExistence(timeout: 10))
        XCTAssertFalse(message(72, in: app).exists)
        for _ in 0..<6 {
            if message(72, in: app).exists { break }
            scroll.swipeUp()
        }
        XCTAssertTrue(message(72, in: app).waitForExistence(timeout: 5))
    }

    func testUnreadAndJumpToLatest() {
        let app = XCUIApplication()
        app.launch()
        let add = app.buttons["addDemoMessage"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        let jump = app.buttons["jumpToLatest"]
        XCTAssertEqual(jump.value as? String, "1 unread")
        jump.tap()
        let cleared = NSPredicate(format: "value == %@", "No unread messages")
        expectation(for: cleared, evaluatedWith: jump)
        waitForExpectations(timeout: 10)
        XCTAssertTrue(message(95, in: app).isHittable)
    }
}
