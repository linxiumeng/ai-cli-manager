import XCTest
@testable import CodexMacConfigurator

@MainActor
final class AppStateFlowTests: XCTestCase {
    func testRunPreviewGeneratesPreviewAndRecommendedEndpoint() async throws {
        let codexDirectory = makeCodexDirectory()
        let preview = ConfigPreview(
            summaryLines: ["preview ready"],
            configTomlBefore: "",
            configTomlAfter: #"model = "gpt-5.4""#,
            authJSONBefore: "",
            authJSONAfter: #"{"apiKey":"key"}"#
        )
        let defaultNode = NodeCandidate(
            id: "default",
            displayName: "Default",
            baseURL: URL(string: "https://default.invalid")!,
            healthcheckPath: "/health",
            supportsAuthValidation: true,
            isDefault: true
        )
        let fastNode = NodeCandidate(
            id: "fast",
            displayName: "Fast",
            baseURL: URL(string: "https://fast.invalid")!,
            healthcheckPath: "/health",
            supportsAuthValidation: true,
            isDefault: false
        )

        let environment = AppState.Environment(
            detectStatus: {
                CodexStatus(
                    isInstalled: true,
                    codexDirectory: codexDirectory,
                    configFileExists: true,
                    authFileExists: true
                )
            },
            installCodex: { .success(log: "ok") },
            loadBuiltInNodes: { [defaultNode, fastNode] },
            validateAPIKey: { _, _ in .valid(message: "ok") },
            benchmarkNodes: { _, _ in
                [
                    NodeBenchmarkResult(id: "default", node: defaultNode, latencyMilliseconds: 80, success: true, message: "ok"),
                    NodeBenchmarkResult(id: "fast", node: fastNode, latencyMilliseconds: 20, success: true, message: "ok")
                ]
            },
            recommendedNode: { results in
                NodeTestService.recommendedNode(from: results)
            },
            generatePreview: { _, _, endpoint, _ in
                XCTAssertEqual(endpoint, fastNode.baseURL)
                return preview
            },
            writePreview: { _, _ in },
            loadCurrentContents: { _ in BackupRestorePayload(configContents: nil, authContents: nil) },
            restoreContents: { _, _, _ in },
            createBackup: { _, _ in
                XCTFail("Preview generation should not create a backup.")
                return self.makeBackupRecord(id: "00000000-0000-0000-0000-000000000111")
            },
            listBackups: { [] },
            loadBackupPayload: { _ in BackupRestorePayload(configContents: nil, authContents: nil) },
            makeRestorePreview: { backup, current, selected in
                PreviewService().makeRestorePreview(backup: backup, currentContents: current, backupContents: selected)
            },
            backupRootDirectory: { FileManager.default.temporaryDirectory }
        )

        let state = AppState(environment: environment)
        state.apiKey = "live-key"
        state.selectedModel = "gpt-5.4"
        state.currentStep = .preview

        await state.runPreview()

        XCTAssertEqual(state.preview, preview)
        XCTAssertEqual(state.recommendedEndpointName, "Fast")
        XCTAssertEqual(state.recommendedEndpointURL, "https://fast.invalid")
        XCTAssertEqual(state.authValidation, .valid(message: "ok"))
    }

    func testApplyPreviewCreatesBackupWritesPreviewAndAdvancesToComplete() async throws {
        let codexDirectory = makeCodexDirectory()
        let preview = ConfigPreview(
            summaryLines: ["模型将更新为 gpt-5.4。"],
            configTomlBefore: "",
            configTomlAfter: #"model = "gpt-5.4""#,
            authJSONBefore: "",
            authJSONAfter: #"{"apiKey":"key"}"#
        )
        let backup = makeBackupRecord(id: "00000000-0000-0000-0000-000000000222")
        var createdBackupReason: String?
        var writeCallCount = 0

        let environment = AppState.Environment(
            detectStatus: {
                CodexStatus(
                    isInstalled: true,
                    codexDirectory: codexDirectory,
                    configFileExists: true,
                    authFileExists: true
                )
            },
            installCodex: { .success(log: "ok") },
            loadBuiltInNodes: { [] },
            validateAPIKey: { _, _ in .valid(message: "ok") },
            benchmarkNodes: { _, _ in [] },
            recommendedNode: { _ in nil },
            generatePreview: { _, _, _, _ in preview },
            writePreview: { _, writtenPreview in
                writeCallCount += 1
                XCTAssertEqual(writtenPreview, preview)
            },
            loadCurrentContents: { _ in BackupRestorePayload(configContents: nil, authContents: nil) },
            restoreContents: { _, _, _ in },
            createBackup: { _, reason in
                createdBackupReason = reason
                return backup
            },
            listBackups: { [backup] },
            loadBackupPayload: { _ in BackupRestorePayload(configContents: nil, authContents: nil) },
            makeRestorePreview: { backup, current, selected in
                PreviewService().makeRestorePreview(backup: backup, currentContents: current, backupContents: selected)
            },
            backupRootDirectory: { FileManager.default.temporaryDirectory }
        )

        let state = AppState(environment: environment)
        state.apiKey = "live-key"
        state.authValidation = .valid(message: "ok")
        state.preview = preview
        state.currentStep = .preview

        await state.applyPreview()

        XCTAssertEqual(writeCallCount, 1)
        XCTAssertEqual(createdBackupReason, "配置写入前自动备份")
        XCTAssertEqual(state.currentStep, .complete)
        XCTAssertEqual(state.latestBackup, backup)
        XCTAssertTrue(state.completionSummaryLines.contains { $0.contains("写入前备份已创建") })
    }

    func testLoadRestorePreviewBuildsDiffAgainstCurrentContents() async throws {
        let codexDirectory = makeCodexDirectory()
        let backup = makeBackupRecord(id: "00000000-0000-0000-0000-000000000333")
        let expectedPreview = RestorePreview(
            backup: backup,
            summaryLines: ["restore preview"],
            configDiff: "--- current/config.toml",
            authDiff: "--- current/auth.json"
        )

        let environment = AppState.Environment(
            detectStatus: {
                CodexStatus(
                    isInstalled: true,
                    codexDirectory: codexDirectory,
                    configFileExists: true,
                    authFileExists: true
                )
            },
            installCodex: { .success(log: "ok") },
            loadBuiltInNodes: { [] },
            validateAPIKey: { _, _ in .valid(message: "ok") },
            benchmarkNodes: { _, _ in [] },
            recommendedNode: { _ in nil },
            generatePreview: { _, _, _, _ in
                ConfigPreview(summaryLines: [], configTomlBefore: "", configTomlAfter: "", authJSONBefore: "", authJSONAfter: "")
            },
            writePreview: { _, _ in },
            loadCurrentContents: { _ in
                BackupRestorePayload(configContents: #"model = "new""#, authContents: #"{"apiKey":"new"}"#)
            },
            restoreContents: { _, _, _ in },
            createBackup: { _, _ in backup },
            listBackups: { [backup] },
            loadBackupPayload: { _ in
                BackupRestorePayload(configContents: #"model = "old""#, authContents: #"{"apiKey":"old"}"#)
            },
            makeRestorePreview: { _, _, _ in expectedPreview },
            backupRootDirectory: { FileManager.default.temporaryDirectory }
        )

        let state = AppState(environment: environment)

        await state.loadRestorePreview(for: backup)

        XCTAssertEqual(state.restorePreview, expectedPreview)
    }

    private func makeCodexDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    private func makeBackupRecord(id: String) -> BackupRecord {
        BackupRecord(
            id: UUID(uuidString: id)!,
            createdAt: Date(timeIntervalSince1970: 1_710_000_000),
            reason: "backup",
            directoryURL: FileManager.default.temporaryDirectory.appendingPathComponent(id, isDirectory: true),
            configBackupURL: FileManager.default.temporaryDirectory.appendingPathComponent("config.toml"),
            authBackupURL: FileManager.default.temporaryDirectory.appendingPathComponent("auth.json")
        )
    }
}
