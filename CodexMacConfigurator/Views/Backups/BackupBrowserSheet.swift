import SwiftUI

struct BackupBrowserSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var appState: AppState
    @State private var showRestoreConfirmation = false

    var body: some View {
        NavigationSplitView {
            List(appState.backupHistory, selection: selectedBackupIDBinding) { backup in
                VStack(alignment: .leading, spacing: 4) {
                    Text(backup.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.subheadline.weight(.semibold))
                    Text(backup.reason)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                .tag(backup.id)
            }
            .navigationTitle("备份历史")
        } detail: {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("恢复预览")
                        .font(.headline)
                    Spacer()
                    if appState.isLoadingRestorePreview {
                        ProgressView()
                    }
                }

                if let restorePreview = appState.restorePreview {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            ForEach(restorePreview.summaryLines, id: \.self) { line in
                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: "arrow.triangle.swap")
                                        .foregroundStyle(Color.accentColor)
                                        .padding(.top, 2)
                                    Text(line)
                                        .font(.subheadline)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }

                            diffBlock(title: "config.toml 差异", content: restorePreview.configDiff)
                            diffBlock(title: "auth.json 差异", content: restorePreview.authDiff)
                        }
                        .padding(.vertical, 4)
                    }

                    HStack {
                        Spacer()
                        Button("恢复这个备份") {
                            showRestoreConfirmation = true
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(appState.canRestoreSelectedBackup == false)
                    }
                } else if appState.backupHistory.isEmpty {
                    Text("还没有可恢复的备份。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    Text("选择左侧任意一个备份，即可查看它与当前配置的不同点。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(24)
        }
        .frame(minWidth: 900, minHeight: 560)
        .task {
            appState.reloadBackupHistory()
            if appState.restorePreview == nil, let first = appState.backupHistory.first {
                await appState.loadRestorePreview(for: first)
            }
        }
        .alert("恢复这个备份？", isPresented: $showRestoreConfirmation) {
            Button("取消", role: .cancel) {}
            Button("恢复", role: .destructive) {
                Task {
                    await appState.restoreSelectedBackup()
                    dismiss()
                }
            }
        } message: {
            Text("恢复前会先为当前状态创建一份安全备份。")
        }
    }
}

private extension BackupBrowserSheet {
    var selectedBackupIDBinding: Binding<BackupRecord.ID?> {
        Binding(
            get: { appState.selectedBackup?.id },
            set: { newValue in
                guard let newValue,
                      let backup = appState.backupHistory.first(where: { $0.id == newValue }) else {
                    return
                }

                Task {
                    await appState.loadRestorePreview(for: backup)
                }
            }
        )
    }

    func diffBlock(title: String, content: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))

            ScrollView(.horizontal) {
                Text(content)
                    .font(.system(.footnote, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            .frame(maxWidth: .infinity, minHeight: 140, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.black.opacity(0.88))
            )
            .foregroundStyle(Color.white.opacity(0.94))
        }
    }
}
