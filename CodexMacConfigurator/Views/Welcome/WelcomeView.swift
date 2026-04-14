import SwiftUI

struct WelcomeView: View {
    @EnvironmentObject private var appState: AppState

    private let fileColumns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                heroSection

                LazyVGrid(columns: fileColumns, spacing: 16) {
                    ForEach(appState.detectionSummary.fileStatuses) { fileStatus in
                        StatusCard(
                            title: fileStatus.title,
                            value: fileStatus.detail,
                            detail: fileStatus.explanation,
                            systemImage: fileStatus.exists ? "checkmark.circle.fill" : "circle.dashed",
                            tone: fileStatus.exists ? .success : .warning
                        )
                    }
                }

                nextStepsSection

                actionRow
            }
            .padding(28)
        }
    }
}

private extension WelcomeView {
    var heroSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Codex Configurator")
                .font(.system(size: 34, weight: .bold))

            Text("为 Codex 做一次安全、可预览的本地配置")
                .font(.title3.weight(.medium))
                .foregroundStyle(.secondary)

            Text(appState.detectionSummary.headline)
                .font(.title2.weight(.semibold))

            Text(appState.detectionSummary.subheadline)
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                Label(
                    appState.codexStatus.isInstalled ? "已检测到 Codex" : "尚未检测到 Codex",
                    systemImage: appState.codexStatus.isInstalled ? "checkmark.shield.fill" : "arrow.down.circle"
                )
                .font(.subheadline.weight(.medium))
                .foregroundStyle(appState.codexStatus.isInstalled ? Color.green : Color.orange)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(
                    Capsule(style: .continuous)
                        .fill((appState.codexStatus.isInstalled ? Color.green : Color.orange).opacity(0.12))
                )

                Text(appState.codexStatus.codexDirectory?.path ?? "~/.codex 尚未出现")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .textSelection(.enabled)
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white, Color(red: 0.94, green: 0.97, blue: 1.0)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
    }

    var nextStepsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(appState.detectionSummary.nextActionTitle)
                .font(.headline)

            Text(appState.detectionSummary.nextActionDetail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 12) {
                nextStepRow(
                    title: "校验 API Key",
                    detail: "确认你填写的 Key 是否可用于后续写入。"
                )
                nextStepRow(
                    title: appState.shouldBenchmarkNodes ? "测速并推荐节点" : "按默认节点继续",
                    detail: appState.shouldBenchmarkNodes ? "如果开启测速，应用会在内置候选节点中找出更合适的地址。" : "如果关闭测速，应用会直接使用默认内置节点。"
                )
                nextStepRow(
                    title: "生成写入前预览",
                    detail: "在真正写入前，先看到摘要与原始配置变更。"
                )
            }
        }
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.86))
        )
    }

    var actionRow: some View {
        HStack(spacing: 14) {
            Button(appState.codexStatus.isInstalled ? "继续配置" : "安装 Codex") {
                appState.handleWelcomePrimaryAction()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            Button("重新检测") {
                appState.refreshLocalStatus()
            }
            .buttonStyle(.bordered)
            .controlSize(.large)

            Spacer()
        }
        .padding(.bottom, 8)
    }

    func nextStepRow(title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.circle")
                .foregroundStyle(Color.accentColor)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))

                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
