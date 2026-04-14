import XCTest

final class CodexMacConfiguratorUITests: XCTestCase {
    func testWelcomeScreenAppears() {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.staticTexts["Codex Configurator"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["为 Codex 做一次安全、可预览的本地配置"].waitForExistence(timeout: 5))
    }
}
