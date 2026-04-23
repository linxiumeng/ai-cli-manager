import Foundation
import XCTest
@testable import CodexMacConfigurator

final class CodexInstallServiceTests: XCTestCase {
    func testDetectInstalledRequiresCodexDirectoryAndUsableCli() throws {
        let tempDir = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let userShellPath = "/bin/bash"

        let codexDirectory = tempDir.appendingPathComponent(".codex", isDirectory: true)
        try FileManager.default.createDirectory(at: codexDirectory, withIntermediateDirectories: true)
        try Data("model = \"gpt-5.4\"".utf8).write(to: codexDirectory.appendingPathComponent("config.toml"))
        try Data("{\"token\":\"secret\"}".utf8).write(to: codexDirectory.appendingPathComponent("auth.json"))

        let shell = ShellRunnerDouble(results: [
            .success(ShellCommandResult(exitCode: 0, output: "startup banner\n\(lookupSentinel)/opt/homebrew/bin/codex\n")),
            .success(ShellCommandResult(exitCode: 0, output: "codex 1.2.3"))
        ])
        let service = CodexInstallService(
            homeDirectory: tempDir,
            shellRunner: shell.runner,
            userShellPathProvider: { userShellPath }
        )

        let status = try service.detectStatus()

        XCTAssertTrue(status.isInstalled)
        XCTAssertEqual(status.codexDirectory, codexDirectory)
        XCTAssertTrue(status.configFileExists)
        XCTAssertTrue(status.authFileExists)
        XCTAssertEqual(shell.invocations, [
            ShellInvocation(launchPath: userShellPath, arguments: ["-lc", bourneLookupCommand("codex")]),
            ShellInvocation(launchPath: userShellPath, arguments: ["-lc", "'/opt/homebrew/bin/codex' --version"])
        ])
    }

    func testInstallUsesTcshCompatibleLookupAndExecution() async throws {
        let tempDir = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let userShellPath = "/bin/tcsh"
        let npmPath = "/usr/local/bin/npm"

        let shell = ShellRunnerDouble(results: [
            .success(ShellCommandResult(exitCode: 0, output: "warning from ~/.login\n\(lookupSentinel)\(npmPath)\n")),
            .success(ShellCommandResult(exitCode: 0, output: "installed via tcsh"))
        ])
        let service = CodexInstallService(
            homeDirectory: tempDir,
            shellRunner: shell.runner,
            userShellPathProvider: { userShellPath }
        )

        let progress = await service.installCodex()

        XCTAssertEqual(progress, .success(log: "installed via tcsh"))
        XCTAssertEqual(shell.invocations, [
            ShellInvocation(launchPath: userShellPath, arguments: ["-c", cshLookupCommand("npm")]),
            ShellInvocation(launchPath: userShellPath, arguments: ["-c", cshScript("'\(npmPath)' install -g @openai/codex")])
        ])
    }

    func testDetectNotInstalledWhenCodexDirectoryExistsButCliIsUnavailable() throws {
        let tempDir = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let userShellPath = "/bin/bash"

        let codexDirectory = tempDir.appendingPathComponent(".codex", isDirectory: true)
        try FileManager.default.createDirectory(at: codexDirectory, withIntermediateDirectories: true)

        let shell = ShellRunnerDouble(results: [
            .success(ShellCommandResult(exitCode: 1, output: "codex not found"))
        ])
        let service = CodexInstallService(
            homeDirectory: tempDir,
            shellRunner: shell.runner,
            userShellPathProvider: { userShellPath }
        )

        let status = try service.detectStatus()

        XCTAssertFalse(status.isInstalled)
        XCTAssertEqual(status.codexDirectory, codexDirectory)
        XCTAssertFalse(status.configFileExists)
        XCTAssertFalse(status.authFileExists)
        XCTAssertEqual(shell.invocations, [
            ShellInvocation(launchPath: userShellPath, arguments: ["-lc", bourneLookupCommand("codex")])
        ])
    }

    func testDetectNotInstalledWhenCodexDirectoryMissingSkipsCliLookup() throws {
        let tempDir = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let shell = ShellRunnerDouble(results: [])
        let service = CodexInstallService(homeDirectory: tempDir, shellRunner: shell.runner)

        let status = try service.detectStatus()

        XCTAssertFalse(status.isInstalled)
        XCTAssertNil(status.codexDirectory)
        XCTAssertFalse(status.configFileExists)
        XCTAssertFalse(status.authFileExists)
        XCTAssertTrue(shell.invocations.isEmpty)
    }

    func testInstallUsesResolvedUserManagedNpmPathWithoutElevation() async throws {
        let tempDir = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let userShellPath = "/bin/bash"
        let npmPath = "\(tempDir.path)/.volta/bin/npm"

        let shell = ShellRunnerDouble(results: [
            .success(ShellCommandResult(exitCode: 0, output: "\(lookupSentinel)\(npmPath)\n")),
            .success(ShellCommandResult(exitCode: 0, output: "installed"))
        ])
        let service = CodexInstallService(
            homeDirectory: tempDir,
            shellRunner: shell.runner,
            userShellPathProvider: { userShellPath }
        )

        let progress = await service.installCodex()

        XCTAssertEqual(progress, .success(log: "installed"))
        XCTAssertEqual(shell.invocations, [
            ShellInvocation(launchPath: userShellPath, arguments: ["-lc", bourneLookupCommand("npm")]),
            ShellInvocation(
                launchPath: userShellPath,
                arguments: ["-lc", "'\(npmPath)' install -g @openai/codex"]
            )
        ])
        XCTAssertTrue(FileManager.default.fileExists(atPath: tempDir.appendingPathComponent(".codex", isDirectory: true).path))
    }

    func testInstallFallsBackToAppleScriptWhenSystemNpmPermissionDenied() async throws {
        let tempDir = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let userShellPath = "/bin/bash"
        let npmPath = "/opt/homebrew/bin/npm"

        let shell = ShellRunnerDouble(results: [
            .success(ShellCommandResult(exitCode: 0, output: "welcome\n\(lookupSentinel)\(npmPath)\n")),
            .success(ShellCommandResult(exitCode: 243, output: "npm ERR! code EACCES\npermission denied")),
            .success(ShellCommandResult(exitCode: 0, output: "installed with privileges"))
        ])
        let service = CodexInstallService(
            homeDirectory: tempDir,
            shellRunner: shell.runner,
            userShellPathProvider: { userShellPath }
        )

        let progress = await service.installCodex()

        XCTAssertEqual(progress, .success(log: "installed with privileges"))
        XCTAssertEqual(shell.invocations, [
            ShellInvocation(launchPath: userShellPath, arguments: ["-lc", bourneLookupCommand("npm")]),
            ShellInvocation(launchPath: userShellPath, arguments: ["-lc", "'\(npmPath)' install -g @openai/codex"]),
            ShellInvocation(
                launchPath: "/usr/bin/osascript",
                arguments: ["-e", "do shell script \"PATH='/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin' '/opt/homebrew/bin/npm' install -g @openai/codex\" with administrator privileges"]
            )
        ])
    }

    func testInstallDoesNotElevateUserManagedNpmPermissionFailure() async throws {
        let tempDir = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let userShellPath = "/bin/bash"

        let userManagedNpm = tempDir.appendingPathComponent(".nvm/versions/node/v22.0.0/bin/npm").path
        let shell = ShellRunnerDouble(results: [
            .success(ShellCommandResult(exitCode: 0, output: "\(lookupSentinel)\(userManagedNpm)\n")),
            .success(ShellCommandResult(exitCode: 243, output: "EACCES: permission denied"))
        ])
        let service = CodexInstallService(
            homeDirectory: tempDir,
            shellRunner: shell.runner,
            userShellPathProvider: { userShellPath }
        )

        let progress = await service.installCodex()

        XCTAssertEqual(progress, .failure(message: "Codex installation failed. Review the installer log and try again.", log: "EACCES: permission denied"))
        XCTAssertEqual(shell.invocations, [
            ShellInvocation(launchPath: userShellPath, arguments: ["-lc", bourneLookupCommand("npm")]),
            ShellInvocation(launchPath: userShellPath, arguments: ["-lc", "'\(userManagedNpm)' install -g @openai/codex"])
        ])
    }

    func testInstallDoesNotElevateNonPermissionFailure() async throws {
        let tempDir = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let userShellPath = "/bin/bash"
        let npmPath = "/opt/homebrew/bin/npm"

        let shell = ShellRunnerDouble(results: [
            .success(ShellCommandResult(exitCode: 0, output: "\(lookupSentinel)\(npmPath)\n")),
            .success(ShellCommandResult(exitCode: 1, output: "npm ERR! network timeout"))
        ])
        let service = CodexInstallService(
            homeDirectory: tempDir,
            shellRunner: shell.runner,
            userShellPathProvider: { userShellPath }
        )

        let progress = await service.installCodex()

        XCTAssertEqual(progress, .failure(message: "Codex installation failed. Review the installer log and try again.", log: "npm ERR! network timeout"))
        XCTAssertEqual(shell.invocations, [
            ShellInvocation(launchPath: userShellPath, arguments: ["-lc", bourneLookupCommand("npm")]),
            ShellInvocation(launchPath: userShellPath, arguments: ["-lc", "'\(npmPath)' install -g @openai/codex"])
        ])
    }

    func testInstallReturnsFailureWhenNpmCannotBeResolved() async throws {
        let tempDir = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let userShellPath = "/bin/bash"

        let shell = ShellRunnerDouble(results: [
            .success(ShellCommandResult(exitCode: 1, output: "npm not found"))
        ])
        let service = CodexInstallService(
            homeDirectory: tempDir,
            shellRunner: shell.runner,
            userShellPathProvider: { userShellPath }
        )

        let progress = await service.installCodex()

        XCTAssertEqual(
            progress,
            .failure(message: "Unable to locate npm in the current shell environment.", log: "npm not found")
        )
        XCTAssertEqual(shell.invocations, [
            ShellInvocation(launchPath: userShellPath, arguments: ["-lc", bourneLookupCommand("npm")])
        ])
    }

    private func makeTemporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}

private let lookupSentinel = "__CODEX_LOOKUP__"

private func bourneLookupCommand(_ command: String) -> String {
    "resolved_path=$(command -v \(command)) && printf '\(lookupSentinel)%s\\n' \"$resolved_path\""
}

private func cshLookupCommand(_ command: String) -> String {
    cshScript(
        """
        set resolved_path=`which \(command)`
        if ( $status == 0 ) then
        printf '\(lookupSentinel)%s\\n' "$resolved_path"
        else
        exit 1
        endif
        """
    )
}

private func cshScript(_ command: String) -> String {
    """
    if ( -r ~/.cshrc ) source ~/.cshrc
    if ( -r ~/.login ) source ~/.login
    \(command)
    """
}

private struct ShellInvocation: Equatable {
    let launchPath: String
    let arguments: [String]
}

private final class ShellRunnerDouble {
    private var queuedResults: [Result<ShellCommandResult, Error>]
    private(set) var invocations: [ShellInvocation] = []

    init(results: [Result<ShellCommandResult, Error>]) {
        self.queuedResults = results
    }

    var runner: ShellRunner {
        ShellRunner { [self] launchPath, arguments in
            invocations.append(ShellInvocation(launchPath: launchPath, arguments: arguments))

            guard !queuedResults.isEmpty else {
                struct UnexpectedInvocationError: LocalizedError {
                    var errorDescription: String? { "unexpected shell invocation" }
                }

                throw UnexpectedInvocationError()
            }

            return try queuedResults.removeFirst().get()
        }
    }
}
