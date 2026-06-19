import SwiftUI

// MARK: - Agent Item Detail View
struct AgentItemDetailView: View {
    let item: ListItem
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            BrutalistTheme.background
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: BrutalistTheme.Spacing.lg) {
                    detailHeader
                    itemCard
                    agentCard

                    if let result = item.agentResult, !result.isEmpty {
                        textBlockCard(title: "RESULT", text: result, tone: BrutalistTheme.ink)
                    }

                    if let err = item.agentError, !err.isEmpty {
                        textBlockCard(title: "ERROR", text: err, tone: BrutalistTheme.danger)
                    }
                }
                .padding(.horizontal, BrutalistTheme.Spacing.md)
                .padding(.top, BrutalistTheme.Spacing.xl)
                .padding(.bottom, BrutalistTheme.Spacing.xxl)
            }
        }
    }

    private var detailHeader: some View {
        HStack(alignment: .top, spacing: BrutalistTheme.Spacing.md) {
            Image(systemName: item.category.icon)
                .font(.system(size: 20, weight: .black))
                .foregroundColor(item.category.walletForegroundColor)
                .frame(width: 42, height: 42)
                .background(realisticCardBackground(for: item.category))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 5) {
                Text("ITEM CARD")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .tracking(1.6)
                    .foregroundColor(BrutalistTheme.inkTertiary)

                Text(item.title)
                    .font(.system(size: 34, weight: .black, design: .default))
                    .foregroundColor(BrutalistTheme.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
            }

            Spacer()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(BrutalistTheme.ink.opacity(0.55))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Done")
        }
    }

    private var itemCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: BrutalistTheme.Spacing.md) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.category.rawValue)
                        .font(.system(size: 24, weight: .black, design: .default))
                        .foregroundColor(item.category.walletForegroundColor)

                    Text(item.priority.label.uppercased())
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.4)
                        .foregroundColor(item.category.walletForegroundColor.opacity(item.category.walletUsesLightText ? 0.68 : 0.58))
                }

                Spacer()

                Text("1")
                    .font(.system(size: 52, weight: .black, design: .default))
                    .foregroundColor(item.category.walletForegroundColor)
            }
            .padding(.horizontal, BrutalistTheme.Spacing.lg)
            .padding(.top, BrutalistTheme.Spacing.md)
            .padding(.bottom, BrutalistTheme.Spacing.sm)

            Rectangle()
                .fill(item.category.walletForegroundColor.opacity(item.category.walletUsesLightText ? 0.18 : 0.14))
                .frame(height: 1)
                .padding(.horizontal, BrutalistTheme.Spacing.lg)

            detailRow(label: "TITLE", value: item.title, foreground: item.category.walletForegroundColor)

            if !item.notes.isEmpty {
                detailRow(label: "NOTES", value: item.notes, foreground: item.category.walletForegroundColor)
            }

            detailRow(label: "CATEGORY", value: item.category.rawValue, foreground: item.category.walletForegroundColor)
            detailRow(label: "PRIORITY", value: item.priority.label, foreground: item.category.walletForegroundColor)
        }
        .background(realisticCardBackground(for: item.category))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(walletCardChrome(for: item.category, cornerRadius: 22))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.black.opacity(item.category.walletUsesLightText ? 0.16 : 0.08), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.20), radius: 24, x: 0, y: 12)
    }

    private var agentCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: BrutalistTheme.Spacing.md) {
                Image(systemName: item.agentStatus.icon)
                    .font(.system(size: 17, weight: .black))
                    .foregroundColor(BrutalistTheme.ink)
                    .frame(width: 36, height: 36)
                    .background(agentStatusTint.opacity(0.16))
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text("AGENT")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .tracking(1.5)
                        .foregroundColor(BrutalistTheme.inkTertiary)

                    Text(item.agentStatus.label)
                        .font(.system(size: 18, weight: .black, design: .default))
                        .foregroundColor(BrutalistTheme.ink)
                }

                Spacer()
            }
            .padding(BrutalistTheme.Spacing.lg)

            if let id = item.agentTaskId {
                mutedDetailRow(label: "TASK ID", value: id)
            }

            if let submitted = item.agentSubmittedAt {
                mutedDetailRow(label: "SUBMITTED", value: submitted.formatted(date: .abbreviated, time: .shortened))
            }

            if let updated = item.agentUpdatedAt {
                mutedDetailRow(label: "UPDATED", value: updated.formatted(date: .abbreviated, time: .shortened))
            }
        }
        .background(BrutalistTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(BrutalistTheme.ink.opacity(0.10), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 14, x: 0, y: 7)
    }

    private func detailRow(label: String, value: String, foreground: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: BrutalistTheme.Spacing.md) {
            Text(label)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(1.2)
                .foregroundColor(foreground.opacity(item.category.walletUsesLightText ? 0.62 : 0.54))
                .frame(width: 74, alignment: .leading)

            Text(value)
                .font(.system(size: 15, weight: .semibold, design: .default))
                .foregroundColor(foreground)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, BrutalistTheme.Spacing.lg)
        .padding(.vertical, BrutalistTheme.Spacing.md)
    }

    private func mutedDetailRow(label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: BrutalistTheme.Spacing.md) {
            Text(label)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(1.2)
                .foregroundColor(BrutalistTheme.inkTertiary)
                .frame(width: 86, alignment: .leading)

            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundColor(BrutalistTheme.inkSecondary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, BrutalistTheme.Spacing.lg)
        .padding(.bottom, BrutalistTheme.Spacing.md)
    }

    private func textBlockCard(title: String, text: String, tone: Color) -> some View {
        VStack(alignment: .leading, spacing: BrutalistTheme.Spacing.sm) {
            Text(title)
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .tracking(1.5)
                .foregroundColor(tone)

            Text(text)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundColor(BrutalistTheme.ink)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(BrutalistTheme.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrutalistTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(tone.opacity(0.18), lineWidth: 1)
        )
    }

    private var agentStatusTint: Color {
        switch item.agentStatus {
        case .none: return BrutalistTheme.inkTertiary
        case .queued: return BrutalistTheme.accentSecondary
        case .running: return BrutalistTheme.warning
        case .done: return BrutalistTheme.success
        case .failed: return BrutalistTheme.danger
        case .cancelled: return BrutalistTheme.inkTertiary
        }
    }
}
