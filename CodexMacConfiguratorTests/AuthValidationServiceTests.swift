import Foundation
import XCTest
@testable import CodexMacConfigurator

final class AuthValidationServiceTests: XCTestCase {
    func testMapsEmptyKeyToInvalidImmediately() async {
        let session = MockHTTPSession { _ in
            XCTFail("Empty keys should not trigger a request.")
            throw URLError(.badURL)
        }
        let service = AuthValidationService(session: session)

        let result = await service.validate(
            apiKey: "   ",
            against: URL(string: "https://example.invalid")!
        )

        XCTAssertEqual(result, .invalid(message: "请输入 API Key。"))
    }

    func testMapsSuccessResponseToValidAndSendsBearerHeader() async throws {
        let recorder = RequestRecorder()
        let session = MockHTTPSession { request in
            await recorder.record(request)
            return (
                Data(),
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 204,
                    httpVersion: nil,
                    headerFields: nil
                )!
            )
        }
        let service = AuthValidationService(session: session)

        let result = await service.validate(
            apiKey: "test-key",
            against: URL(string: "https://example.invalid")!
        )
        let request = try await recorder.singleRequest()

        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
        XCTAssertEqual(request.url?.absoluteString, "https://example.invalid/health")
        XCTAssertEqual(result, .valid(message: "API Key 可用。"))
    }

    func testMapsUnauthorizedResponseToInvalid() async {
        let session = MockHTTPSession { request in
            (
                Data(),
                HTTPURLResponse(
                    url: request.url ?? URL(string: "https://example.invalid")!,
                    statusCode: 401,
                    httpVersion: nil,
                    headerFields: nil
                )!
            )
        }
        let service = AuthValidationService(session: session)

        let result = await service.validate(
            apiKey: "bad-key",
            against: URL(string: "https://example.invalid")!
        )

        XCTAssertEqual(result, .invalid(message: "API Key 无效或权限不足。"))
    }

    func testMapsThrownSessionErrorToNetworkFailure() async {
        let session = MockHTTPSession { _ in
            throw URLError(.notConnectedToInternet)
        }
        let service = AuthValidationService(session: session)

        let result = await service.validate(
            apiKey: "test-key",
            against: URL(string: "https://example.invalid")!
        )

        XCTAssertEqual(result, .networkFailure(message: "网络异常，请稍后重试。"))
    }
}

private final class MockHTTPSession: HTTPDataLoading, @unchecked Sendable {
    typealias Handler = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    private let handler: Handler

    init(handler: @escaping Handler) {
        self.handler = handler
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await handler(request)
    }
}

private actor RequestRecorder {
    private var requests: [URLRequest] = []

    func record(_ request: URLRequest) {
        requests.append(request)
    }

    func singleRequest() throws -> URLRequest {
        try XCTUnwrap(requests.first)
    }
}
