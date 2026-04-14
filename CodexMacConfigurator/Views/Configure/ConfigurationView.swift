import SwiftUI

struct ConfigurationView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                heroSection

                HStack(alignment: .top, spacing: 18) {
                    configurationForm
                    sideSummary
                }

                actionRow
            }
            .padding(28)
        }
    }
}

private extension ConfigurationView {
    var heroSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("填写最少必要配置")
                .font(.system(size: 32, weight: .bold))

            Text("首版只保留三项输入：API Key、是否测速、以及模型选择。其它复杂概念会由应用代为处理。")
                .font(.title3)
                .foregroundStyle(.secondary)

            Text("推荐模型默认已选好，你只需要确认是否保留即可。")
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .padding(28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white, Color(red: 0.95, green: 0.99, blue: 0.97)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
    }

    var configurationForm: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 10) {
                Text("API Key")
                    .font(.headline)

                SecureField("输入用于访问服务的 API Key", text: $appState.apiKey)
                    .textFieldStyle(.roundedBorder)

                Text("应用会在检测页校验这个 Key，并在预览后再写入本地 `auth.json`。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Divider()

            Toggle(isOn: $appState.shouldBenchmarkNodes) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("启用节点测速")
                        .font(.headline)

                    Text("开启后会自动测试内置候选节点，并尽量选出更合适的地址。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Text("模型选择")
                    .font(.headline)

                Picker("模型", selection: $appState.selectedModel) {
                    ForEach(appState.availableModels, id: \.self) { model in
                        Text(model).tag(model)
                    }
                }
                .pickerStyle(.menu)

                Text("推荐值：\(appState.recommendedModel)")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Color.accentColor)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.92))
        )
    }

    var sideSummary: some View {
        VStack(alignment: .leading, spacing: 16) {
            StatusCard(
                title: "当前 API Key 状态",
                value: appState.apiKeyStatusText,
                detail: appState.authValidationDetail,
                systemImage: "key.horizontal",
                tone: appState.trimmedAPIKey.isEmpty ? .warning : .accent
            )

            StatusCard(
                title: "节点策略",
                value: appState.shouldBenchmarkNodes ? "自动测速并推荐" : "使用默认节点",
                detail: appState.benchmarkSummaryText,
                systemImage: appState.shouldBenchmarkNodes ? "bolt.horizontal.circle" : "circle.grid.2x2",
                tone: .accent
            )

            StatusCard(
                title: "接下来",
                value: "进入检测与预览",
                detail: "下一步会展示本机状态、API Key 校验、节点策略和配置变更摘要。",
                systemImage: "doc.text.magnifyingglass",
                tone: .neutral
            )
        }
        .frame(width: 300, alignment: .top)
    }

    var actionRow: some View {
        HStack(spacing: 14) {
            Button("上一步") {
                appState.goBack()
            }
            .buttonStyle(.bordered)
            .controlSize(.large)

            Button("继续到检测与预览") {
                appState.goToPreviewStep()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(appState.canProceedFromConfiguration == false)

            Spacer()
        }
    }
}
