import Foundation

struct BackupRecord: Codable, Equatable, Identifiable {
    let id: UUID
    let createdAt: Date
    let reason: String
    let directoryURL: URL
    let configBackupURL: URL?
    let authBackupURL: URL?
}
