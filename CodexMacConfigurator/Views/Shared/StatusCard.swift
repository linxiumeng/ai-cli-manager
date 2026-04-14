import SwiftUI

enum StatusCardTone {
    case neutral
    case accent
    case success
    case warning
    case danger

    var tint: Color {
        switch self {
        case .neutral:
            return .secondary
        case .accent:
            return Color(red: 0.09, green: 0.41, blue: 0.87)
        case .success:
            return .green
        case .warning:
            return .orange
        case .danger:
            return .red
        }
    }

    var background: Color {
        tint.opacity(0.1)
    }
}

struct StatusCard: View {
    let title: String
    let value: String
    let detail: String
    var systemImage: String = "info.circle"
    var tone: StatusCardTone = .neutral
    var footer: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: systemImage)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(tone.tint)
                    .frame(width: 34, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(tone.background)
                    )

                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)

                Spacer()
            }

            Text(value)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.primary)

            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if let footer, footer.isEmpty == false {
                Divider()

                Text(footer)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.92))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.black.opacity(0.04), lineWidth: 1)
        )
    }
}
