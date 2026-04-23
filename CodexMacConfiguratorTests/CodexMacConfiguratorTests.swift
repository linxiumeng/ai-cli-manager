import XCTest
@testable import CodexMacConfigurator

final class CodexMacConfiguratorTests: XCTestCase {
    @MainActor
    func testAppStepDefaultIsWelcome() {
        let state = AppState()

        XCTAssertEqual(state.currentStep, .welcome)
    }
}
