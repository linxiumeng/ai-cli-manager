import AppKit
import SwiftUI

struct CompletionView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                heroSection

                if let errorMessage = appState.lastErrorMessage {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .padding(.top, 2)

                        Text(errorMessage)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color.orange.opacity(0.12))
                    )
                }

                HStack(alignment: .top, spacing: 16) {
                    StatusCard(
                        title: "当前模型",
                        value: appState.selectedModel,
                        detail: "当前界面配置选择为 \(appState.selectedModel)。",
                        systemImage: "cpu",
                        tone: .accent
                    )

                    StatusCard(
                        title: "当前节点",
                        value: appState.recommendedEndpointName,
                        detail: appState.recommendedEndpointURL,
                        systemImage: "network",
                        tone: .neutral
                    )

                    StatusCard(
                        title: "备份位置",
                        value: appState.latestBackup?.directoryURL.lastPathComponent ?? "暂无新的写入前备份",
                        detail: appState.backupLocationDescription,
                        systemImage: "archivebox",
                        tone: .success
                    )
                }

                VStack(alignment: .leading, spacing: 14) {
                    Text("执行摘要")
                        .font(.headline)

                    if appState.completionSummaryLines.isEmpty {
                        Text("当前还没有新的写入或恢复动作。完成真实写入后，这里会显示摘要。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(appState.completionSummaryLines, id: \.self) { line in
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                    .padding(.top, 2)

                                Text(line)
                                    .font(.subheadline)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(22)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor).opacity(0.92))
                )

                footerButtons
            }
            .padding(28)
        }
        .sheet(isPresented: $appState.isBackupBrowserPresented) {
            BackupBrowserSheet()
                .environmentObject(appState)
        }
    }
}

private extension CompletionView {
    var heroSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(appState.completionTitle, systemImage: "checkmark.seal.fill")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(.green)

            Text(appState.completionDetail)
                .font(.title3)
                .foregroundStyle(.secondary)

            Text("你可以直接打开当前 Codex 配置目录，或者浏览历史备份并查看与当前配置的 diff。")
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .padding(28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white, Color(red: 0.94, green: 1.0, blue: 0.95)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
    }

    var footerButtons: some View {
        HStack(spacing: 14) {
            Button("打开 Codex 配置目录") {
                if let url = appState.codexStatus.codexDirectory {
                    NSWorkspace.shared.open(url)
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(appState.canOpenCodexDirectory == false)

            Button("查看和恢复备份") {
                appState.presentBackupBrowser()
            }
            .buttonStyle(.bordered)
            .controlSize(.large)

            Button("重新开始") {
                appState.restartWizard()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            Spacer()
        }
    }
}
