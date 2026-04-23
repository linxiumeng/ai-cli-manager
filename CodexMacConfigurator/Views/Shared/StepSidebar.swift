import SwiftUI

struct StepSidebar: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Codex Configurator")
                    .font(.system(size: 24, weight: .bold))

                Text("在本机完成安装、检测、预览与配置。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            statusOverview

            VStack(alignment: .leading, spacing: 14) {
                Text("配置步骤")
                    .font(.headline)

                ForEach(Array(AppStep.allCases.enumerated()), id: \.element) { index, step in
                    stepRow(for: step, number: index + 1)
                }

                if appState.isInstallFlowPresented {
                    installBranchRow
                }
            }

            Spacer()

            VStack(alignment: .leading, spacing: 10) {
                Text("当前目标")
                    .font(.headline)

                Text(appState.detectionSummary.nextActionTitle)
                    .font(.subheadline.weight(.medium))

                Text(appState.detectionSummary.nextActionDetail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.white.opacity(0.62))
            )
        }
        .padding(24)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(Color.white.opacity(0.38))
    }
}

private extension StepSidebar {
    var statusOverview: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(appState.codexStatus.isInstalled ? "本机已准备好继续配置" : "本机还需要先安装 Codex")
                .font(.subheadline.weight(.semibold))

            HStack(spacing: 8) {
                Circle()
                    .fill(appState.codexStatus.isInstalled ? Color.green : Color.orange)
                    .frame(width: 8, height: 8)

                Text(appState.codexStatus.isInstalled ? "检测通过" : "等待安装")
                    .font(.footnote.weight(.medium))
            }

            Text(appState.detectionSummary.subheadline)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white.opacity(0.72))
        )
    }

    func stepRow(for step: AppStep, number: Int) -> some View {
        let isActive = appState.currentStep == step && appState.isInstallFlowPresented == false
        let isCompleted = step.rawValue < appState.currentStep.rawValue
        let tint = isActive ? Color.accentColor : (isCompleted ? Color.green : Color.secondary.opacity(0.65))

        return HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(isActive ? tint.opacity(0.18) : Color.black.opacity(0.05))
                    .frame(width: 34, height: 34)

                Group {
                    if isCompleted {
                        Image(systemName: "checkmark")
                    } else {
                        Text("\(number)")
                    }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isActive || isCompleted ? tint : .secondary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title(for: step))
                    .font(.subheadline.weight(isActive ? .semibold : .medium))
                    .foregroundStyle(isActive ? .primary : .secondary)

                Text(subtitle(for: step))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
    }

    var installBranchRow: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.18))
                    .frame(width: 34, height: 34)

                Image(systemName: "arrow.down.circle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.orange)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("安装 Codex")
                    .font(.subheadline.weight(.semibold))

                Text("当前正处于缺少 Codex 的安装分支，安装完成后会回到主配置流程。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.orange.opacity(0.09))
        )
    }

    func title(for step: AppStep) -> String {
        switch step {
        case .welcome:
            return "欢迎"
        case .configure:
            return "填写配置"
        case .preview:
            return "检测与预览"
        case .complete:
            return "完成"
        }
    }

    func subtitle(for step: AppStep) -> String {
        switch step {
        case .welcome:
            return "确认本机是否已安装 Codex，并说明当前本地状态。"
        case .configure:
            return "输入 API Key，决定是否测速，并确认推荐模型。"
        case .preview:
            return "查看检测步骤、配置摘要和原始变更预览。"
        case .complete:
            return "汇总备份位置与后续动作入口。"
        }
    }
}
