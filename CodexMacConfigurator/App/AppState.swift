import Foundation

@MainActor
final class AppState: ObservableObject {
    static let recommendedModelDefault = "gpt-5.4"
    static let availableModelOptions = [
        "gpt-5.4",
        "gpt-5.4-mini",
        "gpt-4.1"
    ]

    enum CompletedAction: Equatable {
        case none
        case applied
        case restored(BackupRecord)
    }

    struct Environment {
        var detectStatus: () throws -> CodexStatus
        var installCodex: () async -> InstallProgress
        var loadBuiltInNodes: () throws -> [NodeCandidate]
        var validateAPIKey: (String, URL) async -> AuthValidationResult
        var benchmarkNodes: ([NodeCandidate], String?) async -> [NodeBenchmarkResult]
        var recommendedNode: ([NodeBenchmarkResult]) -> NodeCandidate?
        var generatePreview: (URL, String, URL, String) throws -> ConfigPreview
        var writePreview: (URL, ConfigPreview) throws -> Void
        var loadCurrentContents: (URL) throws -> BackupRestorePayload
        var restoreContents: (URL, String?, String?) throws -> Void
        var createBackup: (URL, String) throws -> BackupRecord
        var listBackups: () throws -> [BackupRecord]
        var loadBackupPayload: (BackupRecord) throws -> BackupRestorePayload
        var makeRestorePreview: (BackupRecord, BackupRestorePayload, BackupRestorePayload) -> RestorePreview
        var backupRootDirectory: () throws -> URL

        static func live(
            homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser,
            fileManager: FileManager = .default
        ) -> Self {
            let installService = CodexInstallService(
                homeDirectory: homeDirectory,
                fileManager: fileManager
            )

            func backupRoot() throws -> URL {
                guard let baseURL = fileManager.urls(
                    for: .applicationSupportDirectory,
                    in: .userDomainMask
                ).first else {
                    throw CocoaError(.fileNoSuchFile)
                }

                return baseURL
                    .appendingPathComponent("Codex Configurator", isDirectory: true)
                    .appendingPathComponent("backups", isDirectory: true)
            }

            return Self(
                detectStatus: {
                    try installService.detectStatus()
                },
                installCodex: {
                    await installService.installCodex()
                },
                loadBuiltInNodes: {
                    let bundle = Bundle.moduleCompatible
                    guard let url = bundle.url(forResource: "BuiltInNodes", withExtension: "json") else {
                        throw CocoaError(.fileNoSuchFile)
                    }
                    let data = try Data(contentsOf: url)
                    return try JSONDecoder().decode([NodeCandidate].self, from: data)
                },
                validateAPIKey: { apiKey, endpoint in
                    await AuthValidationService().validate(apiKey: apiKey, against: endpoint)
                },
                benchmarkNodes: { nodes, apiKey in
                    await NodeTestService().benchmark(nodes: nodes, apiKey: apiKey)
                },
                recommendedNode: { results in
                    NodeTestService.recommendedNode(from: results)
                },
                generatePreview: { codexDirectory, model, endpoint, apiKey in
                    try CodexConfigService(codexDirectory: codexDirectory).generatePreview(
                        model: model,
                        endpoint: endpoint,
                        apiKey: apiKey
                    )
                },
                writePreview: { codexDirectory, preview in
                    try CodexConfigService(codexDirectory: codexDirectory).write(preview: preview)
                },
                loadCurrentContents: { codexDirectory in
                    try CodexConfigService(codexDirectory: codexDirectory).loadCurrentContents()
                },
                restoreContents: { codexDirectory, config, auth in
                    try CodexConfigService(codexDirectory: codexDirectory).restore(config: config, auth: auth)
                },
                createBackup: { codexDirectory, reason in
                    let service = try BackupService(rootDirectory: backupRoot())
                    return try service.createBackup(
                        configURL: codexDirectory.appendingPathComponent("config.toml"),
                        authURL: codexDirectory.appendingPathComponent("auth.json"),
                        reason: reason
                    )
                },
                listBackups: {
                    try BackupService(rootDirectory: backupRoot()).listBackups()
                },
                loadBackupPayload: { record in
                    try BackupService(rootDirectory: backupRoot()).loadRestorePayload(for: record)
                },
                makeRestorePreview: { backup, currentContents, backupContents in
                    PreviewService().makeRestorePreview(
                        backup: backup,
                        currentContents: currentContents,
                        backupContents: backupContents
                    )
                },
                backupRootDirectory: {
                    try backupRoot()
                }
            )
        }
    }

    @Published var currentStep: AppStep = .welcome
    @Published var codexStatus = CodexStatus(
        isInstalled: false,
        codexDirectory: nil,
        configFileExists: false,
        authFileExists: false
    )
    @Published private(set) var detectionSummary = DetectionSummary.placeholder
    @Published var apiKey = "" {
        didSet { invalidateGeneratedStateForInputChange() }
    }
    @Published var shouldBenchmarkNodes = true {
        didSet { invalidateGeneratedStateForInputChange() }
    }
    @Published private(set) var recommendedModel = AppState.recommendedModelDefault
    @Published var selectedModel = AppState.recommendedModelDefault {
        didSet { invalidateGeneratedStateForInputChange() }
    }
    @Published var availableModels = AppState.availableModelOptions
    @Published var installProgress: InstallProgress = .idle
    @Published var isInstallFlowPresented = false
    @Published var isInstallLogExpanded = false
    @Published var benchmarkResults: [NodeBenchmarkResult] = []
    @Published var authValidation: AuthValidationResult = .idle {
        didSet { refreshDerivedState() }
    }
    @Published var preview: ConfigPreview?
    @Published var isPreviewRawExpanded = false
    @Published var detectionStages: [DetectionStage] = []
    @Published var latestBackup: BackupRecord?
    @Published private(set) var recommendedEndpointName = "默认内置节点"
    @Published private(set) var recommendedEndpointURL = "将在正式检测后更新"
    @Published private(set) var lastErrorMessage: String?
    @Published private(set) var completionSummaryLines: [String] = []
    @Published private(set) var backupHistory: [BackupRecord] = []
    @Published private(set) var restorePreview: RestorePreview?
    @Published private(set) var selectedBackup: BackupRecord?
    @Published var isBackupBrowserPresented = false
    @Published private(set) var isRunningPreview = false
    @Published private(set) var isApplyingPreview = false
    @Published private(set) var isLoadingRestorePreview = false
    @Published private(set) var isRestoringBackup = false

    private let environment: Environment
    private var builtInNodes: [NodeCandidate] = []
    private var selectedEndpoint: NodeCandidate?
    private var completedAction: CompletedAction = .none

    init(
        environment: Environment = .live(),
        performInitialRefresh: Bool = true
    ) {
        self.environment = environment
        if performInitialRefresh {
            refreshLocalStatus()
            reloadBackupHistory()
        } else {
            refreshDerivedState()
        }
    }

    var trimmedAPIKey: String {
        apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var canProceedFromConfiguration: Bool {
        trimmedAPIKey.isEmpty == false
    }

    var isInstallInProgress: Bool {
        switch installProgress {
        case .preparing, .running:
            return true
        case .idle, .success, .failure:
            return false
        }
    }

    var canContinueAfterInstall: Bool {
        guard case .success = installProgress else {
            return false
        }

        return codexStatus.isInstalled
    }

    var installStatusTitle: String {
        switch installProgress {
        case .idle:
            return "准备开始安装"
        case .preparing:
            return "正在准备安装环境"
        case .running:
            return "正在安装 Codex"
        case .success:
            return "Codex 安装完成"
        case .failure:
            return "安装未完成"
        }
    }

    var installStatusDetail: String {
        switch installProgress {
        case .idle:
            return "应用会在本机执行安装命令，并在完成后重新检测 ~/.codex。"
        case .preparing:
            return "正在定位 npm 和当前用户 shell，请稍候。"
        case .running:
            return "安装过程中请保持网络可用，日志可随时展开查看。"
        case let .success(log):
            return log.isEmpty ? "已完成安装，接下来可以继续填写配置。" : "安装已完成，并已重新检测本机状态。"
        case let .failure(message, _):
            return message
        }
    }

    var installLog: String {
        switch installProgress {
        case let .running(log), let .success(log), let .failure(_, log):
            return log
        case .idle:
            return ""
        case .preparing:
            return "正在准备安装命令…"
        }
    }

    var apiKeyStatusText: String {
        trimmedAPIKey.isEmpty ? "未填写" : "已填写，将在写入时更新"
    }

    var authValidationTitle: String {
        switch authValidation {
        case .idle:
            return "尚未校验"
        case .valid:
            return "校验通过"
        case .invalid:
            return "校验失败"
        case .networkFailure:
            return "网络异常"
        }
    }

    var authValidationDetail: String {
        switch authValidation {
        case .idle:
            return trimmedAPIKey.isEmpty ? "输入 API Key 后，将在检测页自动校验。" : "进入检测页后将自动校验该 API Key。"
        case let .valid(message), let .invalid(message), let .networkFailure(message):
            return message
        }
    }

    var benchmarkSummaryText: String {
        if shouldBenchmarkNodes == false {
            return "将跳过测速，使用默认内置节点"
        }
        if benchmarkResults.isEmpty {
            return "将测速并自动选择最快可用节点"
        }
        if benchmarkResults.contains(where: \.success) {
            return "已完成测速，并自动选出当前推荐节点"
        }
        return "节点测速未找到可用结果，已回退到默认内置节点"
    }

    var backupLocationDescription: String {
        if let latestBackup {
            return latestBackup.directoryURL.path
        }
        if let root = try? environment.backupRootDirectory() {
            return root.path
        }
        return "~/Library/Application Support/Codex Configurator/backups"
    }

    var previewTaskID: String {
        [
            String(currentStep.rawValue),
            trimmedAPIKey,
            selectedModel,
            shouldBenchmarkNodes ? "benchmark-on" : "benchmark-off"
        ].joined(separator: "|")
    }

    var canApplyPreview: Bool {
        guard preview != nil, codexStatus.isInstalled, isApplyingPreview == false, isRunningPreview == false else {
            return false
        }

        if case .invalid = authValidation {
            return false
        }

        return true
    }

    var canOpenCodexDirectory: Bool {
        codexStatus.codexDirectory != nil
    }

    var canRestoreSelectedBackup: Bool {
        restorePreview != nil && isRestoringBackup == false
    }

    var completionTitle: String {
        switch completedAction {
        case .none:
            return "已准备好继续后续动作"
        case .applied:
            return "配置写入成功"
        case .restored:
            return "指定备份已恢复"
        }
    }

    var completionDetail: String {
        switch completedAction {
        case .none:
            return "这里会汇总当前生效的模型、节点和备份入口。"
        case .applied:
            return "配置文件已经写入 ~/.codex，写入前备份也已完成。"
        case let .restored(backup):
            return "已恢复 \(formatted(backup.createdAt)) 的备份，同时为恢复前状态创建了新的安全备份。"
        }
    }

    var completionStatusTone: StatusCardTone {
        lastErrorMessage == nil ? .success : .warning
    }

    func refreshLocalStatus() {
        do {
            codexStatus = try environment.detectStatus()
            detectionSummary = DetectionSummary.from(status: codexStatus)
            lastErrorMessage = nil
        } catch {
            codexStatus = CodexStatus(
                isInstalled: false,
                codexDirectory: nil,
                configFileExists: false,
                authFileExists: false
            )
            detectionSummary = DetectionSummary.error(message: error.localizedDescription)
            lastErrorMessage = "读取本机 Codex 状态失败：\(error.localizedDescription)"
        }

        refreshDerivedState()
    }

    func handleWelcomePrimaryAction() {
        if codexStatus.isInstalled {
            currentStep = .configure
            return
        }

        isInstallFlowPresented = true
    }

    func dismissInstallFlow() {
        isInstallFlowPresented = false
    }

    func startInstall() {
        guard isInstallInProgress == false else {
            return
        }

        isInstallFlowPresented = true
        isInstallLogExpanded = true
        installProgress = .preparing

        Task {
            installProgress = .running(log: "正在执行：npm install -g @openai/codex")

            let result = await environment.installCodex()
            installProgress = result
            isInstallLogExpanded = installLog.isEmpty == false

            if case .success = result {
                refreshLocalStatus()
            }
        }
    }

    func continueAfterInstall() {
        guard canContinueAfterInstall else {
            return
        }

        isInstallFlowPresented = false
        currentStep = .configure
    }

    func goToConfigureStep() {
        currentStep = .configure
    }

    func goToPreviewStep() {
        currentStep = .preview
    }

    func goBack() {
        if isInstallFlowPresented {
            dismissInstallFlow()
            return
        }

        switch currentStep {
        case .welcome:
            break
        case .configure:
            currentStep = .welcome
        case .preview:
            currentStep = .configure
        case .complete:
            currentStep = .preview
        }
    }

    func restartWizard() {
        currentStep = .welcome
        isInstallFlowPresented = false
        isPreviewRawExpanded = false
        isBackupBrowserPresented = false
        selectedBackup = nil
        restorePreview = nil
        lastErrorMessage = nil
        completionSummaryLines = []
        completedAction = .none
        invalidateGeneratedStateForInputChange()
        refreshLocalStatus()
        reloadBackupHistory()
    }

    func runPreview() async {
        guard currentStep == .preview else {
            return
        }
        guard isRunningPreview == false else {
            return
        }

        isRunningPreview = true
        lastErrorMessage = nil
        preview = nil
        selectedEndpoint = nil
        recommendedEndpointName = shouldBenchmarkNodes ? "将根据测速结果自动选择" : "默认内置节点"
        recommendedEndpointURL = shouldBenchmarkNodes ? "检测完成后显示推荐地址" : "检测关闭时使用应用内默认地址"
        benchmarkResults = []
        authValidation = .idle
        refreshLocalStatus()

        defer {
            isRunningPreview = false
            refreshDerivedState()
        }

        guard let codexDirectory = codexStatus.codexDirectory, codexStatus.isInstalled else {
            lastErrorMessage = "请先完成 Codex 安装，再继续生成配置预览。"
            return
        }

        do {
            let nodes = try environment.loadBuiltInNodes()
            builtInNodes = nodes

            guard let defaultNode = nodes.first(where: \.isDefault) ?? nodes.first else {
                lastErrorMessage = "没有找到可用的内置节点配置。"
                return
            }

            let endpointNode: NodeCandidate
            if shouldBenchmarkNodes {
                benchmarkResults = await environment.benchmarkNodes(nodes, trimmedAPIKey)
                endpointNode = environment.recommendedNode(benchmarkResults) ?? defaultNode
            } else {
                endpointNode = defaultNode
            }

            selectedEndpoint = endpointNode
            recommendedEndpointName = endpointNode.displayName
            recommendedEndpointURL = endpointNode.baseURL.absoluteString

            authValidation = await environment.validateAPIKey(trimmedAPIKey, endpointNode.baseURL)
            preview = try environment.generatePreview(
                codexDirectory,
                selectedModel,
                endpointNode.baseURL,
                trimmedAPIKey
            )
            reloadBackupHistory()

            if case .networkFailure(let message) = authValidation {
                lastErrorMessage = message
            }
        } catch {
            preview = nil
            lastErrorMessage = userFacingErrorMessage(error)
        }
    }

    func applyPreview() async {
        guard let preview, let codexDirectory = codexStatus.codexDirectory else {
            lastErrorMessage = "当前没有可写入的配置预览。"
            return
        }
        guard canApplyPreview else {
            if case let .invalid(message) = authValidation {
                lastErrorMessage = message
            }
            return
        }

        isApplyingPreview = true
        lastErrorMessage = nil
        defer {
            isApplyingPreview = false
            refreshDerivedState()
        }

        do {
            let backup = try environment.createBackup(codexDirectory, "配置写入前自动备份")
            try environment.writePreview(codexDirectory, preview)
            latestBackup = backup
            completionSummaryLines = preview.summaryLines + [
                "写入前备份已创建：\(backup.directoryURL.path)",
                "当前生效节点：\(recommendedEndpointURL)"
            ]
            completedAction = .applied
            refreshLocalStatus()
            reloadBackupHistory()
            currentStep = .complete
        } catch {
            lastErrorMessage = userFacingErrorMessage(error)
        }
    }

    func presentBackupBrowser() {
        isBackupBrowserPresented = true
        reloadBackupHistory()

        if let currentSelection = selectedBackup {
            Task {
                await loadRestorePreview(for: currentSelection)
            }
        } else if let first = backupHistory.first {
            Task {
                await loadRestorePreview(for: first)
            }
        }
    }

    func reloadBackupHistory() {
        do {
            backupHistory = try environment.listBackups()
            if let selectedBackup,
               backupHistory.contains(where: { $0.id == selectedBackup.id }) == false {
                self.selectedBackup = nil
                restorePreview = nil
            }
        } catch {
            backupHistory = []
        }
    }

    func loadRestorePreview(for backup: BackupRecord) async {
        guard let codexDirectory = codexStatus.codexDirectory else {
            lastErrorMessage = "当前没有可比较的 Codex 配置目录。"
            return
        }

        isLoadingRestorePreview = true
        lastErrorMessage = nil
        defer { isLoadingRestorePreview = false }

        do {
            let currentContents = try environment.loadCurrentContents(codexDirectory)
            let backupContents = try environment.loadBackupPayload(backup)
            restorePreview = environment.makeRestorePreview(
                backup,
                currentContents,
                backupContents
            )
            selectedBackup = backup
        } catch {
            restorePreview = nil
            lastErrorMessage = userFacingErrorMessage(error)
        }
    }

    func restoreSelectedBackup() async {
        guard let codexDirectory = codexStatus.codexDirectory,
              let restorePreview else {
            lastErrorMessage = "请先选择一个备份并生成差异预览。"
            return
        }

        isRestoringBackup = true
        lastErrorMessage = nil
        defer {
            isRestoringBackup = false
            refreshDerivedState()
        }

        do {
            let backupContents = try environment.loadBackupPayload(restorePreview.backup)
            let safetyBackup = try environment.createBackup(codexDirectory, "恢复备份前自动备份")
            try environment.restoreContents(
                codexDirectory,
                backupContents.configContents,
                backupContents.authContents
            )

            latestBackup = safetyBackup
            completionSummaryLines = restorePreview.summaryLines + [
                "恢复前安全备份已创建：\(safetyBackup.directoryURL.path)"
            ]
            completedAction = .restored(restorePreview.backup)
            refreshLocalStatus()
            reloadBackupHistory()
            isBackupBrowserPresented = false
            currentStep = .complete
        } catch {
            lastErrorMessage = userFacingErrorMessage(error)
        }
    }
}

private extension AppState {
    func invalidateGeneratedStateForInputChange() {
        preview = nil
        benchmarkResults = []
        authValidation = .idle
        selectedEndpoint = nil
        recommendedEndpointName = shouldBenchmarkNodes ? "将根据测速结果自动选择" : "默认内置节点"
        recommendedEndpointURL = shouldBenchmarkNodes ? "检测完成后显示推荐地址" : "检测关闭时使用应用内默认地址"
        completedAction = .none
        completionSummaryLines = []
        lastErrorMessage = nil
        restorePreview = nil
        selectedBackup = nil
        refreshDerivedState()
    }

    func refreshDerivedState() {
        detectionSummary = DetectionSummary.from(status: codexStatus)
        refreshDetectionStages()
    }

    func refreshDetectionStages() {
        let benchmarkState: DetectionStage.State
        if shouldBenchmarkNodes == false {
            benchmarkState = .success
        } else if isRunningPreview {
            benchmarkState = .running
        } else if benchmarkResults.isEmpty {
            benchmarkState = .pending
        } else {
            benchmarkState = benchmarkResults.contains(where: \.success) ? .success : .failure
        }

        let previewState: DetectionStage.State
        if isRunningPreview {
            previewState = .running
        } else if preview != nil {
            previewState = .success
        } else if lastErrorMessage != nil && currentStep == .preview {
            previewState = .failure
        } else {
            previewState = .pending
        }

        detectionStages = [
            DetectionStage(
                id: "local-status",
                title: "检查本机 Codex 状态",
                detail: codexStatus.isInstalled ? "已检测到 Codex 与 ~/.codex。" : detectionSummary.subheadline,
                state: codexStatus.isInstalled ? .success : .failure
            ),
            DetectionStage(
                id: "config",
                title: "检查 config.toml",
                detail: codexStatus.configFileExists ? "已发现现有配置文件。" : "当前不存在，将在写入时创建。",
                state: codexStatus.configFileExists ? .success : .pending
            ),
            DetectionStage(
                id: "auth",
                title: "检查 auth.json",
                detail: codexStatus.authFileExists ? "已发现认证文件。" : "当前不存在，将在写入时创建。",
                state: codexStatus.authFileExists ? .success : .pending
            ),
            DetectionStage(
                id: "auth-validation",
                title: "校验 API Key",
                detail: authValidationDetail,
                state: authValidationState
            ),
            DetectionStage(
                id: "benchmark",
                title: "测试内置节点",
                detail: benchmarkSummaryText,
                state: benchmarkState
            ),
            DetectionStage(
                id: "preview",
                title: "生成配置预览",
                detail: previewStageDetail,
                state: previewState
            ),
            DetectionStage(
                id: "backup",
                title: "写入前自动备份",
                detail: latestBackup == nil ? "正式写入时会自动创建备份。" : "最近一次备份位于：\(latestBackup?.directoryURL.lastPathComponent ?? "")",
                state: latestBackup == nil ? .pending : .success
            )
        ]
    }

    var authValidationState: DetectionStage.State {
        switch authValidation {
        case .idle:
            return isRunningPreview ? .running : .pending
        case .valid:
            return .success
        case .invalid, .networkFailure:
            return .failure
        }
    }

    var previewStageDetail: String {
        if let lastErrorMessage, preview == nil, currentStep == .preview {
            return lastErrorMessage
        }
        if let endpoint = selectedEndpoint {
            return "已生成预览，当前将写入节点：\(endpoint.baseURL.absoluteString)"
        }
        if isRunningPreview {
            return "正在根据当前输入生成真实配置预览。"
        }
        return "进入此页后会自动检查状态、测速并生成真实配置预览。"
    }

    func userFacingErrorMessage(_ error: Error) -> String {
        if let localizedError = error as? LocalizedError,
           let description = localizedError.errorDescription,
           description.isEmpty == false {
            return description
        }

        return error.localizedDescription
    }

    func formatted(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

extension AppState {
    struct DetectionSummary: Equatable {
        struct FileStatus: Equatable, Identifiable {
            let id: String
            let title: String
            let detail: String
            let exists: Bool
            let explanation: String
        }

        let headline: String
        let subheadline: String
        let nextActionTitle: String
        let nextActionDetail: String
        let fileStatuses: [FileStatus]

        static let placeholder = DetectionSummary(
            headline: "正在检查本机状态",
            subheadline: "稍候即可看到当前 Mac 上的 Codex 安装与配置情况。",
            nextActionTitle: "接下来会做什么",
            nextActionDetail: "应用会检测本地配置、验证 API Key，并在预览后再写入。",
            fileStatuses: []
        )

        static func error(message: String) -> DetectionSummary {
            DetectionSummary(
                headline: "本机状态暂时无法读取",
                subheadline: "读取 Codex 安装信息时发生错误：\(message)",
                nextActionTitle: "建议操作",
                nextActionDetail: "你可以点击“重新检测”，或者稍后再继续。",
                fileStatuses: []
            )
        }

        static func from(status: CodexStatus) -> DetectionSummary {
            let headline: String
            let subheadline: String
            let nextActionTitle: String
            let nextActionDetail: String

            if status.isInstalled {
                headline = "已检测到 Codex"
                subheadline = "这台 Mac 已具备 Codex 运行环境，接下来可以直接填写最少必要配置。"
                nextActionTitle = "接下来应用会做什么"
                nextActionDetail = "校验 API Key、按需测速节点、生成预览，并在确认后安全写入本地配置。"
            } else if status.codexDirectory != nil {
                headline = "发现了 ~/.codex，但没有找到可用的 codex 命令"
                subheadline = "这通常意味着安装不完整，建议先补装 Codex，再继续配置。"
                nextActionTitle = "建议下一步"
                nextActionDetail = "进入安装页后，应用会尝试自动安装并重新检测本机环境。"
            } else {
                headline = "尚未检测到 Codex"
                subheadline = "还没有发现 Codex 的本地配置目录。你可以先在应用内完成安装。"
                nextActionTitle = "建议下一步"
                nextActionDetail = "安装完成后，应用会继续带你填写 API Key、模型和预览配置结果。"
            }

            let directoryPath = status.codexDirectory?.path ?? "~/.codex（当前未检测到）"

            return DetectionSummary(
                headline: headline,
                subheadline: subheadline,
                nextActionTitle: nextActionTitle,
                nextActionDetail: nextActionDetail,
                fileStatuses: [
                    FileStatus(
                        id: "directory",
                        title: "Codex 配置目录",
                        detail: directoryPath,
                        exists: status.codexDirectory != nil,
                        explanation: status.codexDirectory != nil
                            ? "这里保存 Codex 的本地配置文件，后续写入和备份都会围绕这个目录进行。"
                            : "当前没有检测到配置目录，通常说明 Codex 还没安装，或者安装尚未完成。"
                    ),
                    FileStatus(
                        id: "config",
                        title: "config.toml",
                        detail: status.configFileExists ? "已存在" : "尚未创建",
                        exists: status.configFileExists,
                        explanation: status.configFileExists
                            ? "它决定 Codex 连接哪个服务、用哪个模型。"
                            : "这通常表示还没有做过模型或服务配置，本次流程会按需创建。"
                    ),
                    FileStatus(
                        id: "auth",
                        title: "auth.json",
                        detail: status.authFileExists ? "已存在" : "尚未创建",
                        exists: status.authFileExists,
                        explanation: status.authFileExists
                            ? "它保存访问服务所需的 API Key 等认证信息。"
                            : "这通常表示还没有写入认证信息，本次流程会帮你初始化。"
                    )
                ]
            )
        }
    }

    struct DetectionStage: Equatable, Identifiable {
        enum State: Equatable {
            case pending
            case running
            case success
            case failure
        }

        let id: String
        let title: String
        let detail: String
        let state: State
    }
}
