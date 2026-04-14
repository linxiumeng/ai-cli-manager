import Foundation

final class NodeTestService {
    private let session: any HTTPDataLoading
    private let now: @Sendable () -> Date

    init(
        session: any HTTPDataLoading = URLSession.shared,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.session = session
        self.now = now
    }

    func benchmark(nodes: [NodeCandidate], apiKey: String? = nil) async -> [NodeBenchmarkResult] {
        let session = self.session
        let now = self.now

        return await withTaskGroup(of: (Int, NodeBenchmarkResult).self) { group in
            for (index, node) in nodes.enumerated() {
                group.addTask {
                    let result = await Self.benchmark(
                        node: node,
                        apiKey: apiKey,
                        session: session,
                        now: now
                    )
                    return (index, result)
                }
            }

            var orderedResults = Array<NodeBenchmarkResult?>(repeating: nil, count: nodes.count)
            for await (index, result) in group {
                orderedResults[index] = result
            }

            return orderedResults.compactMap { $0 }
        }
    }

    func benchmark(node: NodeCandidate, apiKey: String? = nil) async -> NodeBenchmarkResult {
        await Self.benchmark(node: node, apiKey: apiKey, session: session, now: now)
    }

    static func recommendedNode(from results: [NodeBenchmarkResult]) -> NodeCandidate? {
        results
            .filter(\.success)
            .sorted(by: isPreferredResult(_:_:))
            .first?
            .node
    }
}

private extension NodeTestService {
    static func benchmark(
        node: NodeCandidate,
        apiKey: String?,
        session: any HTTPDataLoading,
        now: @Sendable () -> Date
    ) async -> NodeBenchmarkResult {
        let requestURL = Self.healthcheckURL(for: node)
        var request = URLRequest(url: requestURL)
        request.timeoutInterval = 5

        let trimmedKey = apiKey?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if node.supportsAuthValidation && trimmedKey.isEmpty == false {
            request.setValue("Bearer \(trimmedKey)", forHTTPHeaderField: "Authorization")
        }

        let startTime = now()

        do {
            let (_, response) = try await session.data(for: request)
            let latency = elapsedMilliseconds(since: startTime, now: now)

            guard let httpResponse = response as? HTTPURLResponse else {
                return NodeBenchmarkResult(
                    id: node.id,
                    node: node,
                    latencyMilliseconds: latency,
                    success: false,
                    message: "服务响应异常，请稍后重试。"
                )
            }

            switch httpResponse.statusCode {
            case 200..<300:
                return NodeBenchmarkResult(
                    id: node.id,
                    node: node,
                    latencyMilliseconds: latency,
                    success: true,
                    message: "ok"
                )
            case 401, 403:
                return NodeBenchmarkResult(
                    id: node.id,
                    node: node,
                    latencyMilliseconds: latency,
                    success: false,
                    message: "API Key 无效或权限不足。"
                )
            default:
                return NodeBenchmarkResult(
                    id: node.id,
                    node: node,
                    latencyMilliseconds: latency,
                    success: false,
                    message: "HTTP \(httpResponse.statusCode)"
                )
            }
        } catch {
            return NodeBenchmarkResult(
                id: node.id,
                node: node,
                latencyMilliseconds: nil,
                success: false,
                message: error.localizedDescription
            )
        }
    }
    static func isPreferredResult(_ lhs: NodeBenchmarkResult, _ rhs: NodeBenchmarkResult) -> Bool {
        let lhsLatency = lhs.latencyMilliseconds ?? Int.max
        let rhsLatency = rhs.latencyMilliseconds ?? Int.max

        if lhsLatency != rhsLatency {
            return lhsLatency < rhsLatency
        }

        if lhs.node.isDefault != rhs.node.isDefault {
            return lhs.node.isDefault
        }

        return lhs.node.id < rhs.node.id
    }

    static func healthcheckURL(for node: NodeCandidate) -> URL {
        let trimmedPath = node.healthcheckPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedPath.isEmpty == false else {
            return node.baseURL
        }

        guard var components = URLComponents(url: node.baseURL, resolvingAgainstBaseURL: false) else {
            return node.baseURL.appendingPathComponent(trimmedPath.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
        }

        let sanitizedBasePath = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let sanitizedHealthcheckPath = trimmedPath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let combinedPath = [sanitizedBasePath, sanitizedHealthcheckPath]
            .filter { $0.isEmpty == false }
            .joined(separator: "/")

        components.path = combinedPath.isEmpty ? "/" : "/" + combinedPath
        return components.url ?? node.baseURL.appendingPathComponent(sanitizedHealthcheckPath)
    }

    static func elapsedMilliseconds(since startTime: Date, now: @Sendable () -> Date) -> Int {
        max(0, Int(now().timeIntervalSince(startTime) * 1_000))
    }
}

extension NodeCandidate: @unchecked Sendable {}
extension NodeBenchmarkResult: @unchecked Sendable {}
