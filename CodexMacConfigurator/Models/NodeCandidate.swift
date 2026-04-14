import Foundation

struct NodeCandidate: Codable, Equatable, Identifiable {
    let id: String
    let displayName: String
    let baseURL: URL
    let healthcheckPath: String
    let supportsAuthValidation: Bool
    let isDefault: Bool
}
