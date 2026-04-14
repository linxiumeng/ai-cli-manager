import Foundation
import XCTest
@testable import CodexMacConfigurator

final class BackupServiceTests: XCTestCase {
    func testCreateBackupPersistsMetadataAndFiles() throws {
        let root = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let service = BackupService(
            rootDirectory: root,
            clock: { Date(timeIntervalSince1970: 1_710_000_000) },
            uuidProvider: { UUID(uuidString: "00000000-0000-0000-0000-000000000111")! }
        )
        let config = root.appendingPathComponent("config.toml")
        let auth = root.appendingPathComponent("auth.json")

        try "model = \"gpt-5.4\"".write(to: config, atomically: true, encoding: .utf8)
        try "{\"apiKey\":\"x\"}".write(to: auth, atomically: true, encoding: .utf8)

        let record = try service.createBackup(configURL: config, authURL: auth, reason: "before write")
        let listed = try service.listBackups()
        let entries = try service.listEntries()

        XCTAssertTrue(FileManager.default.fileExists(atPath: record.directoryURL.path))
        XCTAssertEqual(record.reason, "before write")
        XCTAssertEqual(record.includedFileNames, ["config.toml", "auth.json"])
        XCTAssertEqual(listed.count, 1)
        XCTAssertEqual(listed.first, record)
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.record, record)
        XCTAssertEqual(entries.first?.artifacts.map(\.kind), [.configToml, .authJSON])
        XCTAssertEqual(
            try String(contentsOf: XCTUnwrap(record.configBackupURL), encoding: .utf8),
            "model = \"gpt-5.4\""
        )
        XCTAssertEqual(
            try String(contentsOf: XCTUnwrap(record.authBackupURL), encoding: .utf8),
            "{\"apiKey\":\"x\"}"
        )
        XCTAssertTrue(
            FileManager.default.fileExists(
                atPath: record.directoryURL.appendingPathComponent("backup.json").path
            )
        )
        XCTAssertTrue(FileManager.default.fileExists(atPath: root.appendingPathComponent("backups.json").path))
    }

    func testListBackupsReturnsNewestFirstWithArtifactMetadata() throws {
        let root = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let olderDirectory = root.appendingPathComponent("older-backup", isDirectory: true)
        let newerDirectory = root.appendingPathComponent("newer-backup", isDirectory: true)
        try FileManager.default.createDirectory(at: olderDirectory, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: newerDirectory, withIntermediateDirectories: true)

        let olderConfig = olderDirectory.appendingPathComponent("config.toml")
        let newerAuth = newerDirectory.appendingPathComponent("auth.json")
        try "model = \"old\"".write(to: olderConfig, atomically: true, encoding: .utf8)
        try "{\"apiKey\":\"new\"}".write(to: newerAuth, atomically: true, encoding: .utf8)

        let older = BackupRecord(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000222")!,
            createdAt: Date(timeIntervalSince1970: 10),
            reason: "older snapshot",
            directoryURL: olderDirectory,
            configBackupURL: olderConfig,
            authBackupURL: nil
        )
        let newer = BackupRecord(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000333")!,
            createdAt: Date(timeIntervalSince1970: 20),
            reason: "newer snapshot",
            directoryURL: newerDirectory,
            configBackupURL: nil,
            authBackupURL: newerAuth
        )

        let service = BackupService(rootDirectory: root)
        try service.saveMetadata([older, newer])

        let listed = try service.listBackups()
        let entries = try service.listEntries()

        XCTAssertEqual(listed.map(\.id), [newer.id, older.id])
        XCTAssertEqual(listed.first?.includedFileNames, ["auth.json"])
        XCTAssertEqual(listed.last?.includedFileNames, ["config.toml"])
        XCTAssertEqual(entries.map(\.record.id), [newer.id, older.id])
        XCTAssertEqual(entries.first?.artifacts.map(\.kind), [.authJSON])
        XCTAssertEqual(entries.last?.artifacts.map(\.kind), [.configToml])
    }

    func testLoadRestorePayloadReturnsSelectedBackupContents() throws {
        let root = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let backupDirectory = root.appendingPathComponent("selected-backup", isDirectory: true)
        try FileManager.default.createDirectory(at: backupDirectory, withIntermediateDirectories: true)

        let configURL = backupDirectory.appendingPathComponent("config.toml")
        let authURL = backupDirectory.appendingPathComponent("auth.json")
        try "model = \"old\"".write(to: configURL, atomically: true, encoding: .utf8)
        try "{\"apiKey\":\"old\"}".write(to: authURL, atomically: true, encoding: .utf8)

        let record = BackupRecord(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000444")!,
            createdAt: Date(timeIntervalSince1970: 30),
            reason: "before restore",
            directoryURL: backupDirectory,
            configBackupURL: configURL,
            authBackupURL: authURL
        )

        let service = BackupService(rootDirectory: root)
        try service.saveMetadata([record])

        let payload = try service.loadRestorePayload(for: record)

        XCTAssertEqual(payload.configContents, "model = \"old\"")
        XCTAssertEqual(payload.authContents, "{\"apiKey\":\"old\"}")
    }

    private func makeTemporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}
