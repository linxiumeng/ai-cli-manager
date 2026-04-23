import XCTest
@testable import CodexMacConfigurator

final class ModelLoadingTests: XCTestCase {
    func testBuiltInNodesDecode() throws {
        let bundle = Bundle.moduleCompatible
        let url = try XCTUnwrap(bundle.url(forResource: "BuiltInNodes", withExtension: "json"))
        let data = try Data(contentsOf: url)
        let nodes = try JSONDecoder().decode([NodeCandidate].self, from: data)

        XCTAssertFalse(nodes.isEmpty)
        XCTAssertNotNil(nodes.first?.displayName)
        XCTAssertNotNil(nodes.first?.baseURL)
    }
}
