import Foundation
import Darwin

struct ShellCommandResult: Equatable {
    let exitCode: Int32
    let output: String
}

struct ShellRunner {
    var run: (_ launchPath: String, _ arguments: [String]) throws -> ShellCommandResult

    static let live = ShellRunner { launchPath, arguments in
        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = arguments

        let combinedOutput = Pipe()
        process.standardOutput = combinedOutput
        process.standardError = combinedOutput

        try process.run()
        let outputData = combinedOutput.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        return ShellCommandResult(
            exitCode: process.terminationStatus,
            output: String(decoding: outputData, as: UTF8.self)
        )
    }

    static let failing = ShellRunner { _, _ in
        ShellCommandResult(exitCode: 1, output: "not executed")
    }
}

final class CodexInstallService {
    private static let fallbackShellLaunchPath = "/bin/zsh"
    private static let appleScriptLaunchPath = "/usr/bin/osascript"
    private static let installArguments = ["install", "-g", "@openai/codex"]
    private static let lookupSentinel = "__CODEX_LOOKUP__"

    private let homeDirectory: URL
    private let fileManager: FileManager
    private let shellRunner: ShellRunner
    private let userShellPathProvider: () -> String

    init(
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser,
        fileManager: FileManager = .default,
        shellRunner: ShellRunner = .live,
        userShellPathProvider: @escaping () -> String = CodexInstallService.defaultUserShellPath
    ) {
        self.homeDirectory = homeDirectory
        self.fileManager = fileManager
        self.shellRunner = shellRunner
        self.userShellPathProvider = userShellPathProvider
    }

    func detectStatus() throws -> CodexStatus {
        let codexDirectory = codexDirectoryURL
        var isDirectory: ObjCBool = false
        let directoryExists = fileManager.fileExists(atPath: codexDirectory.path, isDirectory: &isDirectory) && isDirectory.boolValue
        let configFile = codexDirectory.appendingPathComponent("config.toml")
        let authFile = codexDirectory.appendingPathComponent("auth.json")

        guard directoryExists else {
            return CodexStatus(
                isInstalled: false,
                codexDirectory: nil,
                configFileExists: false,
                authFileExists: false
            )
        }

        let codexPath = try resolveCommand(named: "codex")
        let isInstalled = {
            guard let codexPath else { return false }
            return isCommandUsable(at: codexPath, arguments: ["--version"])
        }()

        return CodexStatus(
            isInstalled: isInstalled,
            codexDirectory: codexDirectory,
            configFileExists: fileManager.fileExists(atPath: configFile.path),
            authFileExists: fileManager.fileExists(atPath: authFile.path)
        )
    }

    func installCodex() async -> InstallProgress {
        do {
            let npmResolution = try lookupCommand(named: "npm")
            guard let npmPath = resolvedPath(from: npmResolution) else {
                return .failure(
                    message: "Unable to locate npm in the current shell environment.",
                    log: normalizedLog(npmResolution.output)
                )
            }

            let installResult = try runResolvedCommand(at: npmPath, arguments: Self.installArguments)
            let installLog = normalizedLog(installResult.output)

            if installResult.exitCode == 0 {
                return finalizeSuccessfulInstall(log: installLog)
            }

            guard shouldRetryWithPrivileges(npmPath: npmPath, output: installLog) else {
                return .failure(
                    message: "Codex installation failed. Review the installer log and try again.",
                    log: installLog
                )
            }

            let privilegedInstall = try shellRunner.run(
                Self.appleScriptLaunchPath,
                ["-e", Self.appleScript(for: npmPath)]
            )
            let privilegedLog = normalizedLog(privilegedInstall.output)

            guard privilegedInstall.exitCode == 0 else {
                return .failure(
                    message: "Codex installation failed. Review the installer log and try again.",
                    log: privilegedLog
                )
            }

            return finalizeSuccessfulInstall(log: privilegedLog)
        } catch {
            return .failure(
                message: "Unable to start the Codex installer.",
                log: error.localizedDescription
            )
        }
    }
}

private extension CodexInstallService {
    static func defaultUserShellPath() -> String {
        if let pwEntry = getpwuid(getuid()) {
            let shellPointer = pwEntry.pointee.pw_shell
            if let shellPointer {
                let shellPath = String(cString: shellPointer).trimmingCharacters(in: .whitespacesAndNewlines)
                if isUsableShellPath(shellPath) {
                    return shellPath
                }
            }
        }

        if let environmentShell = ProcessInfo.processInfo.environment["SHELL"]?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           isUsableShellPath(environmentShell) {
            return environmentShell
        }

        return Self.fallbackShellLaunchPath
    }

    var codexDirectoryURL: URL {
        homeDirectory.appendingPathComponent(".codex", isDirectory: true)
    }

    var userShellLaunchPath: String {
        let candidate = userShellPathProvider().trimmingCharacters(in: .whitespacesAndNewlines)
        return candidate.hasPrefix("/") ? candidate : Self.defaultUserShellPath()
    }

    var userShellStrategy: UserShellStrategy {
        UserShellStrategy(launchPath: userShellLaunchPath)
    }

    func resolveCommand(named command: String) throws -> String? {
        resolvedPath(from: try lookupCommand(named: command))
    }

    func lookupCommand(named command: String) throws -> ShellCommandResult {
        let strategy = userShellStrategy
        return try shellRunner.run(
            strategy.launchPath,
            strategy.arguments(for: strategy.lookupCommand(named: command))
        )
    }

    func resolvedPath(from lookup: ShellCommandResult) -> String? {
        guard lookup.exitCode == 0 else {
            return nil
        }

        let candidate = lookup.output
            .split(whereSeparator: \.isNewline)
            .map(String.init)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { $0.hasPrefix(Self.lookupSentinel) }
            .map { String($0.dropFirst(Self.lookupSentinel.count)) }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }

        guard let candidate, candidate.hasPrefix("/") else {
            return nil
        }

        return candidate
    }

    func isCommandUsable(at launchPath: String, arguments: [String]) -> Bool {
        do {
            let result = try runResolvedCommand(at: launchPath, arguments: arguments)
            return result.exitCode == 0
        } catch {
            return false
        }
    }

    func runResolvedCommand(at launchPath: String, arguments: [String]) throws -> ShellCommandResult {
        try runUserShellCommand(Self.shellCommand(executablePath: launchPath, arguments: arguments))
    }

    func runUserShellCommand(_ command: String) throws -> ShellCommandResult {
        let strategy = userShellStrategy
        return try shellRunner.run(
            strategy.launchPath,
            strategy.arguments(for: command)
        )
    }

    func shouldRetryWithPrivileges(npmPath: String, output: String) -> Bool {
        isSystemManagedNpmPath(npmPath) && isPermissionFailure(output)
    }

    func isSystemManagedNpmPath(_ npmPath: String) -> Bool {
        npmPath.hasPrefix("/opt/homebrew/") || npmPath.hasPrefix("/usr/local/") || npmPath.hasPrefix("/usr/bin/")
    }

    func isPermissionFailure(_ output: String) -> Bool {
        let normalized = output.lowercased()
        let markers = [
            "eacces",
            "eperm",
            "permission denied",
            "operation not permitted",
            "access denied",
            "not writable"
        ]

        return markers.contains { normalized.contains($0) }
    }

    func finalizeSuccessfulInstall(log: String) -> InstallProgress {
        do {
            try fileManager.createDirectory(at: codexDirectoryURL, withIntermediateDirectories: true)
        } catch {
            return .failure(
                message: "Codex installed, but the app could not prepare ~/.codex.",
                log: combinedLog(log, error.localizedDescription)
            )
        }

        return .success(log: log.isEmpty ? "Codex installation finished." : log)
    }

    static func appleScript(for npmPath: String) -> String {
        let npmDirectory = URL(fileURLWithPath: npmPath).deletingLastPathComponent().path
        let privilegedPath = "\(npmDirectory):/usr/bin:/bin:/usr/sbin:/sbin"
        let command = "PATH=\(privilegedPath.singleQuotedForShell) \(shellCommand(executablePath: npmPath, arguments: installArguments))"
        return "do shell script \"\(command.appleScriptEscaped)\" with administrator privileges"
    }

    static func shellCommand(executablePath: String, arguments: [String]) -> String {
        let suffix = arguments.isEmpty ? "" : " \(arguments.joined(separator: " "))"
        return "\(executablePath.singleQuotedForShell)\(suffix)"
    }

    static func isUsableShellPath(_ shellPath: String) -> Bool {
        shellPath.hasPrefix("/") && FileManager.default.isExecutableFile(atPath: shellPath)
    }

    func normalizedLog(_ output: String) -> String {
        output.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func combinedLog(_ primary: String, _ secondary: String) -> String {
        let entries = [primary, secondary]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        return entries.joined(separator: "\n")
    }

    enum UserShellStrategy {
        case bourneLike(launchPath: String)
        case cshLike(launchPath: String)

        init(launchPath: String) {
            let shellName = URL(fileURLWithPath: launchPath).lastPathComponent.lowercased()
            switch shellName {
            case "csh", "tcsh":
                self = .cshLike(launchPath: launchPath)
            default:
                self = .bourneLike(launchPath: launchPath)
            }
        }

        var launchPath: String {
            switch self {
            case .bourneLike(let launchPath), .cshLike(let launchPath):
                return launchPath
            }
        }

        func arguments(for command: String) -> [String] {
            switch self {
            case .bourneLike:
                return ["-lc", command]
            case .cshLike:
                return ["-c", cshScript(command)]
            }
        }

        func lookupCommand(named command: String) -> String {
            switch self {
            case .bourneLike:
                return "resolved_path=$(command -v \(command)) && printf '\(CodexInstallService.lookupSentinel)%s\\n' \"$resolved_path\""
            case .cshLike:
                return """
                set resolved_path=`which \(command)`
                if ( $status == 0 ) then
                printf '\(CodexInstallService.lookupSentinel)%s\\n' "$resolved_path"
                else
                exit 1
                endif
                """
            }
        }

        private func cshScript(_ command: String) -> String {
            """
            if ( -r ~/.cshrc ) source ~/.cshrc
            if ( -r ~/.login ) source ~/.login
            \(command)
            """
        }
    }
}

private extension String {
    var appleScriptEscaped: String {
        replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }

    var singleQuotedForShell: String {
        "'\(replacingOccurrences(of: "'", with: "'\"'\"'"))'"
    }
}
