import SwiftUI

struct DetectionPreviewView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(spacing: 20) {
            topSummary

            if let errorMessage = appState.lastErrorMessage {
                errorBanner(message: errorMessage)
            }

            HStack(alignment: .top, spacing: 18) {
                stageList
                previewPanel
            }

            actionRow
        }
        .padding(28)
        .task(id: appState.previewTaskID) {
            await appState.runPreview()
        }
    }
}

private extension DetectionPreviewView {
    var topSummary: some View {
        HStack(alignment: .top, spacing: 16) {
            StatusCard(
                title: "API Key 校验",
                value: appState.authValidationTitle,
                detail: appState.authValidationDetail,
                systemImage: "key.viewfinder",
                tone: authTone
            )

            StatusCard(
                title: "推荐模型",
                value: appState.selectedModel,
                detail: "推荐值为 \(appState.recommendedModel)，你可以在上一步继续调整。",
                systemImage: "cpu",
                tone: .accent
            )

            StatusCard(
                title: "节点策略",
                value: appState.recommendedEndpointName,
                detail: appState.recommendedEndpointURL,
                systemImage: "speedometer",
                tone: .neutral
            )
        }
    }

    func errorBanner(message: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .padding(.top, 2)

            Text(message)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)

            Spacer()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.orange.opacity(0.12))
        )
    }

    var stageList: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("检测步骤")
                .font(.headline)

            ForEach(appState.detectionStages) { stage in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: icon(for: stage.state))
                        .foregroundStyle(color(for: stage.state))
                        .frame(width: 18, height: 18)
                        .padding(.top, 2)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(stage.title)
                            .font(.subheadline.weight(.semibold))

                        Text(stage.detail)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.white.opacity(0.72))
                )
            }

            Spacer(minLength: 0)
        }
        .padding(22)
        .frame(width: 320, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.92))
        )
    }

    var previewPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("写入前预览")
                    .font(.headline)

                if appState.isRunningPreview {
                    previewLoadingView
                } else if let preview = appState.preview {
                    previewContent(preview)
                } else {
                    previewEmptyView
                }
            }
            .padding(22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.92))
        )
    }

    func previewCodeBlock(title: String, content: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))

            ScrollView(.horizontal) {
                Text(content.isEmpty ? "暂无内容" : content)
                    .font(.system(.footnote, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.black.opacity(0.88))
            )
            .foregroundStyle(Color.white.opacity(0.94))
        }
    }

    var previewLoadingView: some View {
        HStack(spacing: 12) {
            ProgressView()
            Text("正在生成真实配置预览…")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    var previewEmptyView: some View {
        Text("还没有生成可用的配置预览。请检查上方错误信息，或返回上一步调整配置。")
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }

    func previewContent(_ preview: ConfigPreview) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            previewSummary(preview.summaryLines)

            if appState.benchmarkResults.isEmpty == false {
                BenchmarkResultsSection(results: appState.benchmarkResults)
            }

            DisclosureGroup("查看原始配置变更", isExpanded: $appState.isPreviewRawExpanded) {
                VStack(alignment: .leading, spacing: 14) {
                    previewCodeBlock(title: "config.toml（写入前）", content: preview.configTomlBefore)
                    previewCodeBlock(title: "config.toml（写入后）", content: preview.configTomlAfter)
                    previewCodeBlock(title: "auth.json（写入前）", content: preview.authJSONBefore)
                    previewCodeBlock(title: "auth.json（写入后）", content: preview.authJSONAfter)
                }
                .padding(.top, 12)
            }
        }
    }

    func previewSummary(_ lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(lines, id: \.self) { line in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "arrow.forward.circle.fill")
                        .foregroundStyle(Color.accentColor)
                        .padding(.top, 1)

                    Text(line)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    var actionRow: some View {
        HStack(spacing: 14) {
            Button("返回填写配置") {
                appState.goBack()
            }
            .buttonStyle(.bordered)
            .controlSize(.large)

            Button(appState.isApplyingPreview ? "正在写入…" : "应用配置") {
                Task {
                    await appState.applyPreview()
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(appState.canApplyPreview == false)

            Spacer()
        }
    }

    var authTone: StatusCardTone {
        switch appState.authValidation {
        case .idle:
            return .warning
        case .valid:
            return .success
        case .invalid:
            return .danger
        case .networkFailure:
            return .warning
        }
    }

    func icon(for state: AppState.DetectionStage.State) -> String {
        switch state {
        case .pending:
            return "circle.dashed"
        case .running:
            return "hourglass"
        case .success:
            return "checkmark.circle.fill"
        case .failure:
            return "xmark.octagon.fill"
        }
    }

    func color(for state: AppState.DetectionStage.State) -> Color {
        switch state {
        case .pending:
            return .secondary
        case .running:
            return .orange
        case .success:
            return .green
        case .failure:
            return .red
        }
    }
}

private struct BenchmarkResultsSection: View {
    let results: [NodeBenchmarkResult]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("节点测速结果")
                .font(.subheadline.weight(.semibold))

            Text(renderedLines)
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    var renderedLines: String {
        results.map { result in
            let suffix = result.success ? "\(result.latencyMilliseconds ?? 0) ms" : result.message
            return "\(result.node.displayName): \(suffix)"
        }.joined(separator: "\n")
    }
}
