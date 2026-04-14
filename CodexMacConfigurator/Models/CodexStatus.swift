import Foundation

struct CodexStatus: Equatable {
    var isInstalled: Bool
    var codexDirectory: URL?
    var configFileExists: Bool
    var authFileExists: Bool
}
