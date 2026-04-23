import Foundation
import XCTest
@testable import CodexMacConfigurator

final class CodexConfigServiceTests: XCTestCase {
    func testGeneratePreviewShowsBeforeAndAfterWhilePreservingUnmanagedContent() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let configURL = directory.appendingPathComponent("config.toml")
        let authURL = directory.appendingPathComponent("auth.json")

        let originalConfig = """
        model = "old-model"
        sandbox = "workspace-write"

        [profiles.default]
        approval_policy = "never"
        """
        let originalAuth = #"{"apiKey":"old-key","workspace":"alpha"}"#

        try originalConfig.write(to: configURL, atomically: true, encoding: .utf8)
        try originalAuth.write(to: authURL, atomically: true, encoding: .utf8)

        let service = CodexConfigService(codexDirectory: directory)
        let preview = try service.generatePreview(
            model: "gpt-5.4",
            endpoint: URL(string: "https://example.invalid/v1")!,
            apiKey: "new-key"
        )

        XCTAssertTrue(preview.configTomlBefore.contains("old-model"))
        XCTAssertTrue(preview.configTomlAfter.contains(#"model = "gpt-5.4""#))
        XCTAssertTrue(preview.configTomlAfter.contains(#"endpoint = "https://example.invalid/v1""#))
        XCTAssertTrue(preview.configTomlAfter.contains(#"sandbox = "workspace-write""#))
        XCTAssertTrue(preview.configTomlAfter.contains("[profiles.default]"))
        XCTAssertTrue(preview.configTomlAfter.contains(#"approval_policy = "never""#))
        XCTAssertTrue(preview.authJSONBefore.contains("old-key"))
        XCTAssertTrue(preview.authJSONAfter.contains("\"apiKey\""))
        XCTAssertTrue(preview.authJSONAfter.contains("new-key"))
        XCTAssertTrue(preview.authJSONAfter.contains("\"workspace\""))
    }

    func testGeneratePreviewFailsForMalformedAuthJSON() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let authURL = directory.appendingPathComponent("auth.json")
        try #"{"apiKey":"old""#.write(to: authURL, atomically: true, encoding: .utf8)

        let service = CodexConfigService(codexDirectory: directory)

        XCTAssertThrowsError(
            try service.generatePreview(
                model: "gpt-5.4",
                endpoint: URL(string: "https://example.invalid/v1")!,
                apiKey: "new-key"
            )
        )
    }

    func testGeneratePreviewFailsForNonObjectAuthJSON() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let authURL = directory.appendingPathComponent("auth.json")
        try #"["old-key"]"#.write(to: authURL, atomically: true, encoding: .utf8)

        let service = CodexConfigService(codexDirectory: directory)

        XCTAssertThrowsError(
            try service.generatePreview(
                model: "gpt-5.4",
                endpoint: URL(string: "https://example.invalid/v1")!,
                apiKey: "new-key"
            )
        )
    }

    func testWritePreviewPersistsRenderedFiles() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let configURL = directory.appendingPathComponent("config.toml")
        let authURL = directory.appendingPathComponent("auth.json")
        let preview = ConfigPreview(
            summaryLines: ["preview ready"],
            configTomlBefore: "",
            configTomlAfter: #"model = "gpt-5.4""#,
            authJSONBefore: "",
            authJSONAfter: #"{"apiKey":"new-key"}"#
        )

        let service = CodexConfigService(codexDirectory: directory)
        try service.write(preview: preview)

        XCTAssertEqual(try String(contentsOf: configURL, encoding: .utf8), preview.configTomlAfter)
        XCTAssertEqual(try String(contentsOf: authURL, encoding: .utf8), preview.authJSONAfter)
    }

    func testWritePreviewRollsBackConfigWhenAuthWriteFails() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let configURL = directory.appendingPathComponent("config.toml")
        let authURL = directory.appendingPathComponent("auth.json")
        try #"model = "current""#.write(to: configURL, atomically: true, encoding: .utf8)
        try FileManager.default.createDirectory(at: authURL, withIntermediateDirectories: true)

        let preview = ConfigPreview(
            summaryLines: ["preview ready"],
            configTomlBefore: #"model = "current""#,
            configTomlAfter: #"model = "new""#,
            authJSONBefore: "",
            authJSONAfter: #"{"apiKey":"new-key"}"#
        )

        let service = CodexConfigService(codexDirectory: directory)

        XCTAssertThrowsError(try service.write(preview: preview))
        XCTAssertEqual(try String(contentsOf: configURL, encoding: .utf8), #"model = "current""#)

        var isDirectory: ObjCBool = false
        XCTAssertTrue(FileManager.default.fileExists(atPath: authURL.path, isDirectory: &isDirectory))
        XCTAssertTrue(isDirectory.boolValue)
    }

    func testRestoreReplacesExistingFilesAndRemovesMissingArtifacts() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let configURL = directory.appendingPathComponent("config.toml")
        let authURL = directory.appendingPathComponent("auth.json")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try #"model = "current""#.write(to: configURL, atomically: true, encoding: .utf8)
        try #"{"apiKey":"current"}"#.write(to: authURL, atomically: true, encoding: .utf8)

        let service = CodexConfigService(codexDirectory: directory)
        try service.restore(config: #"model = "backup""#, auth: nil)

        XCTAssertEqual(try String(contentsOf: configURL, encoding: .utf8), #"model = "backup""#)
        XCTAssertFalse(FileManager.default.fileExists(atPath: authURL.path))
    }

    func testRestoreRollsBackConfigWhenAuthRestoreFails() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let configURL = directory.appendingPathComponent("config.toml")
        let authURL = directory.appendingPathComponent("auth.json")
        try #"model = "current""#.write(to: configURL, atomically: true, encoding: .utf8)
        try FileManager.default.createDirectory(at: authURL, withIntermediateDirectories: true)

        let service = CodexConfigService(codexDirectory: directory)

        XCTAssertThrowsError(try service.restore(config: #"model = "backup""#, auth: #"{"apiKey":"backup"}"#))
        XCTAssertEqual(try String(contentsOf: configURL, encoding: .utf8), #"model = "current""#)

        var isDirectory: ObjCBool = false
        XCTAssertTrue(FileManager.default.fileExists(atPath: authURL.path, isDirectory: &isDirectory))
        XCTAssertTrue(isDirectory.boolValue)
    }

    func testMakeRestorePreviewProducesReadableDiffs() {
        let backup = BackupRecord(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000555")!,
            createdAt: Date(timeIntervalSince1970: 50),
            reason: "before restore",
            directoryURL: URL(fileURLWithPath: "/tmp/backup"),
            configBackupURL: URL(fileURLWithPath: "/tmp/backup/config.toml"),
            authBackupURL: nil
        )
        let currentContents = BackupRestorePayload(
            configContents: """
            model = "gpt-5.4"
            endpoint = "https://new.example"
            """,
            authContents: #"{"apiKey":"new-key"}"#
        )
        let backupContents = BackupRestorePayload(
            configContents: """
            model = "gpt-4.1"
            endpoint = "https://old.example"
            """,
            authContents: nil
        )

        let preview = PreviewService().makeRestorePreview(
            backup: backup,
            currentContents: currentContents,
            backupContents: backupContents
        )

        XCTAssertEqual(preview.backup, backup)
        XCTAssertTrue(preview.summaryLines.contains { $0.contains("before restore") })
        XCTAssertTrue(preview.summaryLines.contains { $0.contains("config.toml") })
        XCTAssertTrue(preview.configDiff.contains(#"-model = "gpt-5.4""#))
        XCTAssertTrue(preview.configDiff.contains(#"+model = "gpt-4.1""#))
        XCTAssertTrue(preview.authDiff.contains("--- current/auth.json"))
        XCTAssertTrue(preview.authDiff.contains(#"-{"apiKey":"new-key"}"#))
    }

    func testMakeRestorePreviewTreatsTrailingNewlineOnlyDifferenceAsNoChange() {
        let backup = BackupRecord(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000556")!,
            createdAt: Date(timeIntervalSince1970: 60),
            reason: "newline only",
            directoryURL: URL(fileURLWithPath: "/tmp/backup"),
            configBackupURL: URL(fileURLWithPath: "/tmp/backup/config.toml"),
            authBackupURL: URL(fileURLWithPath: "/tmp/backup/auth.json")
        )

        let preview = PreviewService().makeRestorePreview(
            backup: backup,
            currentContents: BackupRestorePayload(
                configContents: #"model = "gpt-5.4""#,
                authContents: #"{"apiKey":"key"}"#
            ),
            backupContents: BackupRestorePayload(
                configContents: #"model = "gpt-5.4""# + "\n",
                authContents: #"{"apiKey":"key"}"# + "\r\n"
            )
        )

        XCTAssertTrue(preview.summaryLines.contains("config.toml: 无变化。"))
        XCTAssertTrue(preview.summaryLines.contains("auth.json: 无变化。"))
        XCTAssertTrue(preview.configDiff.contains(" No changes"))
        XCTAssertTrue(preview.authDiff.contains(" No changes"))
    }

    private func makeTemporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}
