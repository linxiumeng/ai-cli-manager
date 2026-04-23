import Foundation

protocol HTTPDataLoading: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

extension URLSession: HTTPDataLoading {}

enum AuthValidationResult: Equatable {
    case idle
    case valid(message: String)
    case invalid(message: String)
    case networkFailure(message: String)
}

final class AuthValidationService {
    private let session: any HTTPDataLoading

    init(session: any HTTPDataLoading = URLSession.shared) {
        self.session = session
    }

    func validate(
        apiKey: String,
        against baseURL: URL,
        healthcheckPath: String = "/health"
    ) async -> AuthValidationResult {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedKey.isEmpty == false else {
            return .invalid(message: "请输入 API Key。")
        }

        var request = URLRequest(url: Self.healthcheckURL(baseURL: baseURL, path: healthcheckPath))
        request.timeoutInterval = 5
        request.setValue("Bearer \(trimmedKey)", forHTTPHeaderField: "Authorization")

        do {
            let (_, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                return .networkFailure(message: "服务响应异常，请稍后重试。")
            }

            switch httpResponse.statusCode {
            case 200..<300:
                return .valid(message: "API Key 可用。")
            case 401, 403:
                return .invalid(message: "API Key 无效或权限不足。")
            default:
                return .networkFailure(message: "服务暂时不可用，请稍后重试。")
            }
        } catch {
            return .networkFailure(message: "网络异常，请稍后重试。")
        }
    }
}

private extension AuthValidationService {
    static func healthcheckURL(baseURL: URL, path: String) -> URL {
        let trimmedPath = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedPath.isEmpty == false else {
            return baseURL
        }

        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            return baseURL.appendingPathComponent(trimmedPath.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
        }

        let sanitizedBasePath = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let sanitizedHealthcheckPath = trimmedPath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let combinedPath = [sanitizedBasePath, sanitizedHealthcheckPath]
            .filter { $0.isEmpty == false }
            .joined(separator: "/")

        components.path = combinedPath.isEmpty ? "/" : "/" + combinedPath
        return components.url ?? baseURL.appendingPathComponent(sanitizedHealthcheckPath)
    }
}
