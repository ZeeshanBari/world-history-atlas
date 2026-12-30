import XCTest

final class AtlasUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    private func start() {
        app.launch()
        XCTAssertTrue(button("Find").waitForExistence(timeout: 240), "The atlas did not open")
        sleep(2)
    }

    private func button(_ label: String) -> XCUIElement {
        // A button that can stay pressed, such as Listen, is a switch and not a button for the test runner.
        let types = [XCUIElement.ElementType.button, .switch, .toggle, .checkBox].map(\.rawValue)
        return app.webViews.descendants(matching: .any).matching(NSPredicate(format: "elementType IN %@ AND label CONTAINS[c] %@", types, label)).firstMatch
    }

    private func picture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testFindReadAndOpenWikipedia() {
        start()
        picture("1-start")
        button("Find").tap()
        let field = app.webViews.descendants(matching: .any).matching(NSPredicate(format: "elementType IN %@", [XCUIElement.ElementType.searchField.rawValue, XCUIElement.ElementType.textField.rawValue])).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 30))
        field.tap()
        field.typeText("Ibn Battuta")
        sleep(2)
        picture("2-find")
        let result = button("Traveller")
        XCTAssertTrue(result.waitForExistence(timeout: 30))
        result.tap()
        sleep(3)
        picture("3-card")
        let link = app.webViews.links.matching(NSPredicate(format: "label CONTAINS[c] 'Wikipedia'")).firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 30))
        link.tap()
        let address = app.descendants(matching: .any).matching(NSPredicate(format: "elementType != %lu AND (label CONTAINS 'wikipedia.org' OR value CONTAINS 'wikipedia.org')", XCUIElement.ElementType.link.rawValue)).firstMatch
        let opened = address.waitForExistence(timeout: 60)
        sleep(20)
        picture("4-wikipedia")
        XCTAssertTrue(opened, "Wikipedia did not open on top of the atlas")
    }

    func testListenStartsAndStops() {
        start()
        button("Listen").tap()
        XCTAssertTrue(button("Stop").waitForExistence(timeout: 30))
        sleep(3)
        XCTAssertTrue(button("Stop").exists, "The voice stopped too early")
        button("Stop").tap()
        XCTAssertTrue(button("Listen").waitForExistence(timeout: 30))
    }

    func testProgressStaysAfterRestart() {
        start()
        button("Today").tap()
        button("Hide the story").tap()
        XCTAssertTrue(button("Show the story").waitForExistence(timeout: 30))
        sleep(2)
        app.terminate()
        start()
        XCTAssertTrue(button("Show the story").exists, "The saved state is lost")
        picture("5-after-restart")
    }

    func testLandscape() {
        start()
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(3)
        picture("6-landscape")
        XCTAssertTrue(button("Find").isHittable)
    }
}
