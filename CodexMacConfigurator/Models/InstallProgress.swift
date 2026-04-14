import Foundation

enum InstallProgress: Equatable {
    case idle
    case preparing
    case running(log: String)
    case success(log: String)
    case failure(message: String, log: String)
}
