import SwiftUI

struct RootView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(nsColor: .windowBackgroundColor),
                    Color(red: 0.93, green: 0.96, blue: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            HStack(spacing: 0) {
                StepSidebar()
                    .frame(width: 252)

                Divider()

                VStack(spacing: 0) {
                    header
                    Divider()
                    currentPage
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .background(Color(nsColor: .windowBackgroundColor).opacity(0.92))
                }
            }
            .background(.ultraThickMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(Color.white.opacity(0.55), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.08), radius: 24, y: 16)
            .padding(20)
        }
    }
}

private extension RootView {
    var header: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(headerTitle)
                    .font(.system(size: 22, weight: .semibold))

                Text(headerSubtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            statusBadge

            Button("重新检测") {
                appState.refreshLocalStatus()
            }
            .buttonStyle(.bordered)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 22)
        .background(Color.white.opacity(0.55))
    }

    @ViewBuilder
    var currentPage: some View {
        switch appState.currentStep {
        case .welcome:
            if appState.isInstallFlowPresented {
                InstallCodexView()
            } else {
                WelcomeView()
            }
        case .configure:
            ConfigurationView()
        case .preview:
            DetectionPreviewView()
        case .complete:
            CompletionView()
        }
    }

    var headerTitle: String {
        if appState.isInstallFlowPresented {
            return "安装 Codex"
        }

        switch appState.currentStep {
        case .welcome:
            return "欢迎开始"
        case .configure:
            return "填写最少必要配置"
        case .preview:
            return "检测与预览"
        case .complete:
            return "完成"
        }
    }

    var headerSubtitle: String {
        if appState.isInstallFlowPresented {
            return "如果本机还没有 Codex，这里会引导你完成安装并继续后续配置。"
        }

        switch appState.currentStep {
        case .welcome:
            return "先确认本机状态，再决定是直接配置还是先安装 Codex。"
        case .configure:
            return "只保留 API Key、测速开关和模型选择三项必要输入。"
        case .preview:
            return "先看清楚将发生什么，再进入后续写入与备份流程。"
        case .complete:
            return "这里会汇总当前选择、备份位置和下一步可执行动作。"
        }
    }

    var statusBadge: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(appState.codexStatus.isInstalled ? Color.green : Color.orange)
                .frame(width: 8, height: 8)

            Text(appState.codexStatus.isInstalled ? "已检测到 Codex" : "未检测到 Codex")
                .font(.footnote.weight(.medium))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            Capsule(style: .continuous)
                .fill(appState.codexStatus.isInstalled ? Color.green.opacity(0.14) : Color.orange.opacity(0.16))
        )
    }
}
