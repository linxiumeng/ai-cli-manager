import Foundation

struct BackupArtifact: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable {
        case configToml
        case authJSON

        var fileName: String {
            switch self {
            case .configToml:
                return "config.toml"
            case .authJSON:
                return "auth.json"
            }
        }
    }

    let kind: Kind
    let relativePath: String
    let byteCount: Int
}

struct BackupCatalogEntry: Codable, Equatable {
    let record: BackupRecord
    let artifacts: [BackupArtifact]
}

struct BackupRestorePayload: Equatable {
    let configContents: String?
    let authContents: String?
}

extension BackupRecord {
    var includedFileNames: [String] {
        var names: [String] = []

        if configBackupURL != nil {
            names.append(BackupArtifact.Kind.configToml.fileName)
        }
        if authBackupURL != nil {
            names.append(BackupArtifact.Kind.authJSON.fileName)
        }

        return names
    }
}

final class BackupService {
    private let rootDirectory: URL
    private let metadataURL: URL
    private let fileManager: FileManager
    private let clock: () -> Date
    private let uuidProvider: () -> UUID

    init(
        rootDirectory: URL,
        fileManager: FileManager = .default,
        clock: @escaping () -> Date = Date.init,
        uuidProvider: @escaping () -> UUID = UUID.init
    ) {
        self.rootDirectory = rootDirectory
        self.metadataURL = rootDirectory.appendingPathComponent("backups.json")
        self.fileManager = fileManager
        self.clock = clock
        self.uuidProvider = uuidProvider
    }

    func createBackup(configURL: URL?, authURL: URL?, reason: String) throws -> BackupRecord {
        try fileManager.createDirectory(at: rootDirectory, withIntermediateDirectories: true)

        let backupID = uuidProvider()
        let createdAt = clock()
        let directoryURL = rootDirectory.appendingPathComponent(
            Self.directoryName(for: createdAt, id: backupID),
            isDirectory: true
        )
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        let configBackupURL = try copyItemIfPresent(from: configURL, kind: .configToml, to: directoryURL)
        let authBackupURL = try copyItemIfPresent(from: authURL, kind: .authJSON, to: directoryURL)

        let record = BackupRecord(
            id: backupID,
            createdAt: createdAt,
            reason: reason,
            directoryURL: directoryURL,
            configBackupURL: configBackupURL,
            authBackupURL: authBackupURL
        )

        var entries = try loadEntries()
        entries.removeAll { $0.record.id == record.id }
        entries.insert(try makeEntry(from: record), at: 0)
        try persist(entries)
        return record
    }

    func listBackups() throws -> [BackupRecord] {
        try listEntries().map(\.record)
    }

    func listEntries() throws -> [BackupCatalogEntry] {
        sortEntries(try loadEntries())
    }

    func loadRestorePayload(for record: BackupRecord) throws -> BackupRestorePayload {
        BackupRestorePayload(
            configContents: try loadContentsIfPresent(at: record.configBackupURL),
            authContents: try loadContentsIfPresent(at: record.authBackupURL)
        )
    }

    func saveMetadata(_ records: [BackupRecord]) throws {
        let entries = try records.map(makeEntry(from:))
        try persist(sortEntries(entries))
    }
}

private extension BackupService {
    static func directoryName(for createdAt: Date, id: UUID) -> String {
        "\(timestampFormatter.string(from: createdAt))-\(id.uuidString.lowercased())"
    }

    static let timestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        return formatter
    }()

    var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    var legacyDecoder: JSONDecoder {
        JSONDecoder()
    }

    var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    func copyItemIfPresent(from sourceURL: URL?, kind: BackupArtifact.Kind, to directoryURL: URL) throws -> URL? {
        guard let sourceURL else {
            return nil
        }

        let destinationURL = directoryURL.appendingPathComponent(kind.fileName)
        if fileManager.fileExists(atPath: destinationURL.path) {
            try fileManager.removeItem(at: destinationURL)
        }
        try fileManager.copyItem(at: sourceURL, to: destinationURL)
        return destinationURL
    }

    func loadContentsIfPresent(at url: URL?) throws -> String? {
        guard let url else {
            return nil
        }

        return try String(contentsOf: url, encoding: .utf8)
    }

    func loadEntries() throws -> [BackupCatalogEntry] {
        if fileManager.fileExists(atPath: metadataURL.path) {
            let data = try Data(contentsOf: metadataURL)
            if let entries = tryDecodeEntries(from: data) {
                return entries
            }
        }

        return try loadEntriesFromManifests()
    }

    func loadEntriesFromManifests() throws -> [BackupCatalogEntry] {
        guard fileManager.fileExists(atPath: rootDirectory.path) else {
            return []
        }

        let urls = try fileManager.contentsOfDirectory(
            at: rootDirectory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )

        let entries = try urls.compactMap { url -> BackupCatalogEntry? in
            let values = try url.resourceValues(forKeys: [.isDirectoryKey])
            guard values.isDirectory == true else {
                return nil
            }

            let manifestURL = url.appendingPathComponent("backup.json")
            guard fileManager.fileExists(atPath: manifestURL.path) else {
                return nil
            }

            let data = try Data(contentsOf: manifestURL)
            return try decodeManifest(from: data)
        }

        return sortEntries(entries)
    }

    func tryDecodeEntries(from data: Data) -> [BackupCatalogEntry]? {
        if let entries = try? decoder.decode([BackupCatalogEntry].self, from: data) {
            return entries
        }
        if let entries = try? legacyDecoder.decode([BackupCatalogEntry].self, from: data) {
            return entries
        }
        if let records = try? decoder.decode([BackupRecord].self, from: data) {
            return try? records.map(makeEntry(from:))
        }
        if let records = try? legacyDecoder.decode([BackupRecord].self, from: data) {
            return try? records.map(makeEntry(from:))
        }

        return nil
    }

    func decodeManifest(from data: Data) throws -> BackupCatalogEntry {
        if let entry = try? decoder.decode(BackupCatalogEntry.self, from: data) {
            return entry
        }
        if let entry = try? legacyDecoder.decode(BackupCatalogEntry.self, from: data) {
            return entry
        }

        return try decoder.decode(BackupCatalogEntry.self, from: data)
    }

    func makeEntry(from record: BackupRecord) throws -> BackupCatalogEntry {
        BackupCatalogEntry(
            record: record,
            artifacts: [
                makeArtifact(kind: .configToml, url: record.configBackupURL, directoryURL: record.directoryURL),
                makeArtifact(kind: .authJSON, url: record.authBackupURL, directoryURL: record.directoryURL)
            ].compactMap { $0 }
        )
    }

    func makeArtifact(kind: BackupArtifact.Kind, url: URL?, directoryURL: URL) -> BackupArtifact? {
        guard let url else {
            return nil
        }

        let relativePath: String
        if url.deletingLastPathComponent().standardizedFileURL == directoryURL.standardizedFileURL {
            relativePath = url.lastPathComponent
        } else {
            relativePath = url.path
        }

        let byteCount = (try? Data(contentsOf: url).count) ?? 0
        return BackupArtifact(kind: kind, relativePath: relativePath, byteCount: byteCount)
    }

    func persist(_ entries: [BackupCatalogEntry]) throws {
        try fileManager.createDirectory(at: rootDirectory, withIntermediateDirectories: true)

        let sortedEntries = sortEntries(entries)
        let data = try encoder.encode(sortedEntries)
        try data.write(to: metadataURL, options: .atomic)

        for entry in sortedEntries {
            try persistManifest(for: entry)
        }
    }

    func persistManifest(for entry: BackupCatalogEntry) throws {
        try fileManager.createDirectory(at: entry.record.directoryURL, withIntermediateDirectories: true)
        let manifestURL = entry.record.directoryURL.appendingPathComponent("backup.json")
        let data = try encoder.encode(entry)
        try data.write(to: manifestURL, options: .atomic)
    }

    func sortEntries(_ entries: [BackupCatalogEntry]) -> [BackupCatalogEntry] {
        entries.sorted { lhs, rhs in
            if lhs.record.createdAt != rhs.record.createdAt {
                return lhs.record.createdAt > rhs.record.createdAt
            }

            return lhs.record.id.uuidString < rhs.record.id.uuidString
        }
    }
}
