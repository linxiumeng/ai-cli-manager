import Foundation

enum CodexConfigServiceError: Error, LocalizedError {
    case malformedAuthJSON
    case nonObjectAuthJSON

    var errorDescription: String? {
        switch self {
        case .malformedAuthJSON:
            return "auth.json is not valid JSON and cannot be safely updated."
        case .nonObjectAuthJSON:
            return "auth.json must contain a JSON object to be safely updated."
        }
    }
}

final class CodexConfigService {
    private let codexDirectory: URL
    private let fileManager: FileManager

    init(codexDirectory: URL, fileManager: FileManager = .default) {
        self.codexDirectory = codexDirectory
        self.fileManager = fileManager
    }

    private var configURL: URL {
        codexDirectory.appendingPathComponent("config.toml")
    }

    private var authURL: URL {
        codexDirectory.appendingPathComponent("auth.json")
    }

    func loadCurrentContents() throws -> BackupRestorePayload {
        BackupRestorePayload(
            configContents: try loadContentsIfPresent(at: configURL),
            authContents: try loadContentsIfPresent(at: authURL)
        )
    }

    func generatePreview(model: String, endpoint: URL, apiKey: String) throws -> ConfigPreview {
        let currentContents = try loadCurrentContents()
        let configAfter = renderConfigToml(
            existing: currentContents.configContents,
            model: model,
            endpoint: endpoint.absoluteString
        )
        let authAfter = try renderAuthJSON(existing: currentContents.authContents, apiKey: apiKey)

        return ConfigPreview(
            summaryLines: [
                "模型将更新为 \(model)。",
                "节点地址将更新为 \(endpoint.absoluteString)。",
                currentContents.authContents == nil ? "将创建 auth.json 并写入 API Key。" : "将更新 auth.json 中的 API Key。"
            ],
            configTomlBefore: currentContents.configContents ?? "",
            configTomlAfter: configAfter,
            authJSONBefore: currentContents.authContents ?? "",
            authJSONAfter: authAfter
        )
    }

    func write(preview: ConfigPreview) throws {
        try performTransaction([
            FileChange(url: configURL, contents: preview.configTomlAfter),
            FileChange(url: authURL, contents: preview.authJSONAfter)
        ])
    }

    func restore(config: String?, auth: String?) throws {
        try performTransaction([
            FileChange(url: configURL, contents: config),
            FileChange(url: authURL, contents: auth)
        ])
    }
}

private extension CodexConfigService {
    struct FileChange {
        let url: URL
        let contents: String?
    }

    struct FileSnapshot {
        let originalURL: URL
        let backupURL: URL?
    }

    func loadContentsIfPresent(at url: URL) throws -> String? {
        guard fileManager.fileExists(atPath: url.path) else {
            return nil
        }

        return try String(contentsOf: url, encoding: .utf8)
    }

    func performTransaction(_ changes: [FileChange]) throws {
        try fileManager.createDirectory(at: codexDirectory, withIntermediateDirectories: true)

        let transactionDirectory = codexDirectory.appendingPathComponent(
            ".codex-config-transaction-\(UUID().uuidString)",
            isDirectory: true
        )
        try fileManager.createDirectory(at: transactionDirectory, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: transactionDirectory) }

        let snapshots = try changes.enumerated().map { index, change in
            try snapshot(for: change.url, index: index, transactionDirectory: transactionDirectory)
        }

        do {
            for change in changes {
                try apply(change)
            }
        } catch {
            rollback(snapshots)
            throw error
        }
    }

    func snapshot(for url: URL, index: Int, transactionDirectory: URL) throws -> FileSnapshot {
        guard fileManager.fileExists(atPath: url.path) else {
            return FileSnapshot(originalURL: url, backupURL: nil)
        }

        let backupURL = transactionDirectory.appendingPathComponent("backup-\(index)-\(url.lastPathComponent)")
        try fileManager.copyItem(at: url, to: backupURL)
        return FileSnapshot(originalURL: url, backupURL: backupURL)
    }

    func apply(_ change: FileChange) throws {
        guard let contents = change.contents else {
            if fileManager.fileExists(atPath: change.url.path) {
                try fileManager.removeItem(at: change.url)
            }
            return
        }

        try contents.write(to: change.url, atomically: true, encoding: .utf8)
    }

    func rollback(_ snapshots: [FileSnapshot]) {
        for snapshot in snapshots.reversed() {
            if fileManager.fileExists(atPath: snapshot.originalURL.path) {
                try? fileManager.removeItem(at: snapshot.originalURL)
            }

            if let backupURL = snapshot.backupURL {
                try? fileManager.copyItem(at: backupURL, to: snapshot.originalURL)
            }
        }
    }

    func renderConfigToml(existing: String?, model: String, endpoint: String) -> String {
        let normalizedExisting = normalizeLineEndings(existing ?? "")
        let lines = normalizedExisting.isEmpty
            ? []
            : normalizedExisting.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)

        let firstSectionIndex = lines.firstIndex { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            return trimmed.hasPrefix("[")
        } ?? lines.count

        var topLevelLines = Array(lines[..<firstSectionIndex])
        let sectionLines = firstSectionIndex < lines.count ? Array(lines[firstSectionIndex...]) : []

        upsertTopLevel(key: "model", value: tomlString(model), in: &topLevelLines)
        upsertTopLevel(key: "endpoint", value: tomlString(endpoint), in: &topLevelLines)

        while topLevelLines.last?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true {
            topLevelLines.removeLast()
        }

        let combinedLines: [String]
        if sectionLines.isEmpty {
            combinedLines = topLevelLines
        } else if topLevelLines.isEmpty {
            combinedLines = sectionLines
        } else {
            combinedLines = topLevelLines + [""] + sectionLines
        }

        return combinedLines.joined(separator: "\n")
    }

    func renderAuthJSON(existing: String?, apiKey: String) throws -> String {
        var dictionary: [String: Any] = [:]

        if let existing {
            let data = Data(existing.utf8)
            let object: Any

            do {
                object = try JSONSerialization.jsonObject(with: data)
            } catch {
                throw CodexConfigServiceError.malformedAuthJSON
            }

            guard let existingDictionary = object as? [String: Any] else {
                throw CodexConfigServiceError.nonObjectAuthJSON
            }

            dictionary = existingDictionary
        }

        dictionary["apiKey"] = apiKey
        if dictionary["token"] != nil {
            dictionary["token"] = apiKey
        }

        let data = try JSONSerialization.data(withJSONObject: dictionary, options: [.prettyPrinted, .sortedKeys])
        return String(decoding: data, as: UTF8.self)
    }

    func upsertTopLevel(key: String, value: String, in lines: inout [String]) {
        let pattern = #"^\s*\#(key)\s*="#

        if let index = lines.firstIndex(where: { $0.range(of: pattern, options: .regularExpression) != nil }) {
            let leadingWhitespace = lines[index].prefix { $0.isWhitespace }
            lines[index] = "\(leadingWhitespace)\(key) = \(value)"
            return
        }

        lines.append("\(key) = \(value)")
    }

    func tomlString(_ value: String) -> String {
        let escapedValue = value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escapedValue)\""
    }

    func normalizeLineEndings(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
    }
}
