import Foundation
import XCTest
@testable import CodexMacConfigurator

final class NodeTestServiceTests: XCTestCase {
    func testRecommendedNodeChoosesLowestLatencySuccess() {
        let primary = makeNode(id: "a", host: "a.invalid", isDefault: true)
        let secondary = makeNode(id: "b", host: "b.invalid", isDefault: false)

        let results = [
            NodeBenchmarkResult(
                id: "a",
                node: primary,
                latencyMilliseconds: 120,
                success: true,
                message: "ok"
            ),
            NodeBenchmarkResult(
                id: "b",
                node: secondary,
                latencyMilliseconds: 80,
                success: true,
                message: "ok"
            )
        ]

        XCTAssertEqual(NodeTestService.recommendedNode(from: results)?.id, "b")
    }

    func testRecommendedNodeIgnoresFailuresAndUnknownLatencies() {
        let defaultNode = makeNode(id: "default", host: "default.invalid", isDefault: true)
        let fastNode = makeNode(id: "fast", host: "fast.invalid", isDefault: false)

        let results = [
            NodeBenchmarkResult(
                id: "default",
                node: defaultNode,
                latencyMilliseconds: nil,
                success: true,
                message: "pending"
            ),
            NodeBenchmarkResult(
                id: "failed",
                node: fastNode,
                latencyMilliseconds: 20,
                success: false,
                message: "timeout"
            ),
            NodeBenchmarkResult(
                id: "fast",
                node: fastNode,
                latencyMilliseconds: 35,
                success: true,
                message: "ok"
            )
        ]

        XCTAssertEqual(NodeTestService.recommendedNode(from: results)?.id, "fast")
    }

    func testBenchmarkBuildsAuthRequestComposesHealthcheckURLAndMapsSuccess() async throws {
        let recorder = RequestRecorder()
        let node = NodeCandidate(
            id: "secure",
            displayName: "Secure",
            baseURL: URL(string: "https://example.invalid/v1")!,
            healthcheckPath: " /healthz ",
            supportsAuthValidation: true,
            isDefault: false
        )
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
        let service = NodeTestService(
            session: session,
            now: { Date(timeIntervalSinceReferenceDate: 1_000) }
        )

        let result = await service.benchmark(node: node, apiKey: "  live-key  ")
        let request = try await recorder.singleRequest()

        XCTAssertEqual(request.url?.absoluteString, "https://example.invalid/v1/healthz")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer live-key")
        XCTAssertEqual(request.timeoutInterval, 5)
        XCTAssertEqual(result.id, node.id)
        XCTAssertTrue(result.success)
        XCTAssertEqual(result.latencyMilliseconds, 0)
        XCTAssertEqual(result.message, "ok")
    }

    func testBenchmarkMapsTransportErrorsToFailureResults() async {
        let node = makeNode(id: "timeout", host: "timeout.invalid")
        let timeoutError = URLError(.timedOut)
        let session = MockHTTPSession { _ in
            throw timeoutError
        }
        let service = NodeTestService(session: session)

        let result = await service.benchmark(node: node, apiKey: "key")

        XCTAssertEqual(result.id, node.id)
        XCTAssertFalse(result.success)
        XCTAssertNil(result.latencyMilliseconds)
        XCTAssertEqual(result.message, timeoutError.localizedDescription)
    }

    func testBenchmarkNodesRunsIndependentRequestsConcurrentlyAndPreservesInputOrder() async {
        let tracker = ConcurrencyTracker()
        let nodes = [
            makeNode(id: "first", host: "first.invalid"),
            makeNode(id: "second", host: "second.invalid"),
            makeNode(id: "third", host: "third.invalid")
        ]
        let delays: [String: UInt64] = [
            "first": 250_000_000,
            "second": 50_000_000,
            "third": 150_000_000
        ]
        let session = MockHTTPSession { request in
            try await tracker.runTracked {
                let host = try XCTUnwrap(request.url?.host)
                let nodeID = host.replacingOccurrences(of: ".invalid", with: "")
                try await Task.sleep(nanoseconds: delays[nodeID] ?? 0)
                return (
                    Data(),
                    HTTPURLResponse(
                        url: try XCTUnwrap(request.url),
                        statusCode: 200,
                        httpVersion: nil,
                        headerFields: nil
                    )!
                )
            }
        }
        let service = NodeTestService(
            session: session,
            now: { Date(timeIntervalSinceReferenceDate: 1_000) }
        )

        let results = await service.benchmark(nodes: nodes, apiKey: "key")

        XCTAssertEqual(results.map(\.id), nodes.map(\.id))
        XCTAssertEqual(results.map(\.success), [true, true, true])
        let maxConcurrentRequests = await tracker.maxConcurrentRequests()
        XCTAssertGreaterThanOrEqual(maxConcurrentRequests, 2)
    }

    private func makeNode(id: String, host: String, isDefault: Bool = false) -> NodeCandidate {
        NodeCandidate(
            id: id,
            displayName: id,
            baseURL: URL(string: "https://\(host)")!,
            healthcheckPath: "/health",
            supportsAuthValidation: true,
            isDefault: isDefault
        )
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

private actor ConcurrencyTracker {
    private var activeRequests = 0
    private var maxConcurrentRequestsValue = 0

    func runTracked<T: Sendable>(
        _ operation: @Sendable () async throws -> T
    ) async rethrows -> T {
        activeRequests += 1
        maxConcurrentRequestsValue = max(maxConcurrentRequestsValue, activeRequests)
        defer {
            activeRequests -= 1
        }

        return try await operation()
    }

    func maxConcurrentRequests() -> Int {
        maxConcurrentRequestsValue
    }
}
