import Foundation

final class PreviewService {
    func makeRestorePreview(
        backup: BackupRecord,
        currentContents: BackupRestorePayload,
        backupContents: BackupRestorePayload
    ) -> RestorePreview {
        RestorePreview(
            backup: backup,
            summaryLines: summaryLines(
                for: backup,
                currentContents: currentContents,
                backupContents: backupContents
            ),
            configDiff: diff(
                fileName: "config.toml",
                current: currentContents.configContents,
                backup: backupContents.configContents
            ),
            authDiff: diff(
                fileName: "auth.json",
                current: currentContents.authContents,
                backup: backupContents.authContents
            )
        )
    }
}

private extension PreviewService {
    var dateFormatter: ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }

    func summaryLines(
        for backup: BackupRecord,
        currentContents: BackupRestorePayload,
        backupContents: BackupRestorePayload
    ) -> [String] {
        var lines = [
            "将恢复 \(dateFormatter.string(from: backup.createdAt)) 的备份。"
        ]

        if backup.reason.isEmpty == false {
            lines.append("备份原因：\(backup.reason)")
        }

        lines.append(changeSummary(for: "config.toml", current: currentContents.configContents, backup: backupContents.configContents))
        lines.append(changeSummary(for: "auth.json", current: currentContents.authContents, backup: backupContents.authContents))
        return lines
    }

    func changeSummary(for fileName: String, current: String?, backup: String?) -> String {
        switch (normalizedForComparison(current), normalizedForComparison(backup)) {
        case let (current?, backup?) where current == backup:
            return "\(fileName): 无变化。"
        case (.none, .none):
            return "\(fileName): 当前与备份中都不存在。"
        case (.some, .none):
            return "\(fileName): 将移除当前文件并恢复为缺失状态。"
        case (.none, .some):
            return "\(fileName): 将从备份中重新创建。"
        case (.some, .some):
            return "\(fileName): 将替换为备份版本。"
        }
    }

    func diff(fileName: String, current: String?, backup: String?) -> String {
        let currentLabel = current == nil ? "/dev/null" : "current/\(fileName)"
        let backupLabel = backup == nil ? "/dev/null" : "backup/\(fileName)"

        guard normalizedForComparison(current) != normalizedForComparison(backup) else {
            return [
                "--- \(currentLabel)",
                "+++ \(backupLabel)",
                " No changes"
            ].joined(separator: "\n")
        }

        let edits = lineDiff(from: lines(in: current), to: lines(in: backup))
        return ([
            "--- \(currentLabel)",
            "+++ \(backupLabel)"
        ] + edits.map(\.rendered)).joined(separator: "\n")
    }

    func normalizedForComparison(_ text: String?) -> String? {
        guard let text else {
            return nil
        }

        var normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        while normalized.hasSuffix("\n") {
            normalized.removeLast()
        }

        return normalized
    }

    func lines(in text: String?) -> [String] {
        guard let normalized = normalizedForComparison(text) else {
            return []
        }

        guard normalized.isEmpty == false else {
            return []
        }

        return normalized.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    }

    func lineDiff(from currentLines: [String], to backupLines: [String]) -> [DiffEdit] {
        var table = Array(
            repeating: Array(repeating: 0, count: backupLines.count + 1),
            count: currentLines.count + 1
        )

        if currentLines.isEmpty == false && backupLines.isEmpty == false {
            for currentIndex in stride(from: currentLines.count - 1, through: 0, by: -1) {
                for backupIndex in stride(from: backupLines.count - 1, through: 0, by: -1) {
                    if currentLines[currentIndex] == backupLines[backupIndex] {
                        table[currentIndex][backupIndex] = table[currentIndex + 1][backupIndex + 1] + 1
                    } else {
                        table[currentIndex][backupIndex] = max(
                            table[currentIndex + 1][backupIndex],
                            table[currentIndex][backupIndex + 1]
                        )
                    }
                }
            }
        }

        var edits: [DiffEdit] = []
        var currentIndex = 0
        var backupIndex = 0

        while currentIndex < currentLines.count && backupIndex < backupLines.count {
            if currentLines[currentIndex] == backupLines[backupIndex] {
                edits.append(.context(currentLines[currentIndex]))
                currentIndex += 1
                backupIndex += 1
            } else if table[currentIndex + 1][backupIndex] >= table[currentIndex][backupIndex + 1] {
                edits.append(.removed(currentLines[currentIndex]))
                currentIndex += 1
            } else {
                edits.append(.added(backupLines[backupIndex]))
                backupIndex += 1
            }
        }

        while currentIndex < currentLines.count {
            edits.append(.removed(currentLines[currentIndex]))
            currentIndex += 1
        }

        while backupIndex < backupLines.count {
            edits.append(.added(backupLines[backupIndex]))
            backupIndex += 1
        }

        return edits
    }
}

private enum DiffEdit {
    case context(String)
    case removed(String)
    case added(String)

    var rendered: String {
        switch self {
        case let .context(line):
            return " \(line)"
        case let .removed(line):
            return "-\(line)"
        case let .added(line):
            return "+\(line)"
        }
    }
}
