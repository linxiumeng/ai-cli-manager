import Foundation

struct RestorePreview: Equatable {
    let backup: BackupRecord
    let summaryLines: [String]
    let configDiff: String
    let authDiff: String
}
