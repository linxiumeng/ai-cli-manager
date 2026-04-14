import Foundation

struct NodeBenchmarkResult: Equatable, Identifiable {
    let id: String
    let node: NodeCandidate
    let latencyMilliseconds: Int?
    let success: Bool
    let message: String
}
