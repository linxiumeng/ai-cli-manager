import SwiftUI

struct InstallCodexView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                heroSection

                HStack(alignment: .top, spacing: 16) {
                    StatusCard(
                        title: "安装状态",
                        value: appState.installStatusTitle,
                        detail: appState.installStatusDetail,
                        systemImage: statusImage,
                        tone: statusTone
                    )

                    StatusCard(
                        title: "安装方式",
                        value: "自动执行 npm 全局安装",
                        detail: "应用会尝试执行 `npm install -g @openai/codex`，成功后自动重新检测 ~/.codex。",
                        systemImage: "terminal",
                        tone: .accent
                    )
                }

                VStack(alignment: .leading, spacing: 16) {
                    Text("安装日志")
                        .font(.headline)

                    DisclosureGroup(
                        isExpanded: $appState.isInstallLogExpanded,
                        content: { logSection },
                        label: {
                            Text(appState.installLog.isEmpty ? "当前没有可展示的日志" : "展开查看安装输出")
                                .font(.subheadline.weight(.medium))
                        }
                    )
                }
                .padding(22)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor).opacity(0.9))
                )

                actionRow
            }
            .padding(28)
        }
    }
}

private extension InstallCodexView {
    var heroSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("先把 Codex 安装好")
                .font(.system(size: 32, weight: .bold))

            Text("当前本机还不能直接进入配置流程。这里会先完成安装，再自动回到填写配置的步骤。")
                .font(.title3)
                .foregroundStyle(.secondary)

            Text("安装过程中不会直接修改你的配置文件，只会先准备 Codex 运行环境。")
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .padding(28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white, Color(red: 1.0, green: 0.97, blue: 0.93)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
    }

    var logSection: some View {
        ScrollView {
            Text(appState.installLog.isEmpty ? "安装开始后，这里会显示实时输出。" : appState.installLog)
                .font(.system(.footnote, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
        }
        .frame(minHeight: 140, maxHeight: 240)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.black.opacity(0.88))
        )
        .foregroundStyle(Color.white.opacity(0.94))
    }

    var actionRow: some View {
        HStack(spacing: 14) {
            Button(primaryButtonTitle) {
                primaryAction()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(primaryButtonDisabled)

            Button("返回欢迎页") {
                appState.dismissInstallFlow()
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(appState.isInstallInProgress)

            Spacer()
        }
    }

    var statusTone: StatusCardTone {
        switch appState.installProgress {
        case .idle, .preparing, .running:
            return .warning
        case .success:
            return .success
        case .failure:
            return .danger
        }
    }

    var statusImage: String {
        switch appState.installProgress {
        case .idle:
            return "arrow.down.circle"
        case .preparing:
            return "gearshape.2"
        case .running:
            return "hourglass"
        case .success:
            return "checkmark.circle.fill"
        case .failure:
            return "exclamationmark.triangle.fill"
        }
    }

    var primaryButtonTitle: String {
        if appState.canContinueAfterInstall {
            return "继续填写配置"
        }

        return appState.isInstallInProgress ? "安装中…" : "开始安装"
    }

    var primaryButtonDisabled: Bool {
        appState.isInstallInProgress
    }

    func primaryAction() {
        if appState.canContinueAfterInstall {
            appState.continueAfterInstall()
        } else {
            appState.startInstall()
        }
    }
}
