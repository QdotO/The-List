import SwiftUI

// MARK: - Wallet Stack Item Row
struct WalletStackItemRow: View {
    let item: ListItem
    let foreground: Color
    let secondary: Color
    let usesLightText: Bool
    let onToggle: () -> Void
    let onDelete: () -> Void
    let onDetail: () -> Void

    var body: some View {
        HStack(spacing: BrutalistTheme.Spacing.md) {
            Button(action: onToggle) {
                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundColor(foreground)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.isCompleted ? "Mark \(item.title) as incomplete" : "Mark \(item.title) as complete")

            VStack(alignment: .leading, spacing: 6) {
                Text(item.title)
                    .font(.system(size: 16, weight: .semibold, design: .default))
                    .foregroundColor(foreground)
                    .strikethrough(item.isCompleted, color: secondary)
                    .lineLimit(2)

                HStack(spacing: BrutalistTheme.Spacing.sm) {
                    if item.priority == .high && !item.isCompleted {
                        WalletMetaChip(title: "URGENT", foreground: foreground, usesLightText: usesLightText)
                    }

                    if let expirationDate = item.expirationDate, !item.isCompleted {
                        WalletMetaChip(
                            title: expirationText(expirationDate).uppercased(),
                            foreground: foreground,
                            usesLightText: usesLightText
                        )
                    }

                    if item.agentStatus != .none {
                        WalletMetaChip(title: item.agentStatus.label.uppercased(), foreground: foreground, usesLightText: usesLightText)
                    }
                }
            }

            Spacer(minLength: BrutalistTheme.Spacing.sm)

            Button(action: onDetail) {
                Image(systemName: "ellipsis")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(foreground)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Show details for \(item.title)")

            Button(action: onDelete) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .black))
                    .foregroundColor(foreground)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete \(item.title)")
        }
        .padding(.horizontal, BrutalistTheme.Spacing.lg)
        .padding(.vertical, BrutalistTheme.Spacing.md)
        .contentShape(Rectangle())
        .onTapGesture(perform: onDetail)
    }

    private func expirationText(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) {
            return "Today"
        } else if Calendar.current.isDateInTomorrow(date) {
            return "Tomorrow"
        } else {
            return date.formatted(date: .numeric, time: .omitted)
        }
    }
}

struct WalletMetaChip: View {
    let title: String
    let foreground: Color
    let usesLightText: Bool

    var body: some View {
        Text(title)
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            .tracking(0.8)
            .foregroundColor(foreground)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(foreground.opacity(usesLightText ? 0.16 : 0.11))
            .clipShape(Capsule())
    }
}

struct CompletedDrawerRow: View {
    let item: ListItem
    let foreground: Color
    let onToggle: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: BrutalistTheme.Spacing.md) {
            Button(action: onToggle) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 18, weight: .bold))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Mark \(item.title) as incomplete")

            Text(item.title)
                .font(.system(size: 14, weight: .semibold, design: .default))
                .lineLimit(1)
                .strikethrough()

            Spacer()

            Button(action: onDelete) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .black))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete \(item.title)")
        }
        .foregroundColor(foreground)
        .padding(.horizontal, BrutalistTheme.Spacing.lg)
        .padding(.vertical, BrutalistTheme.Spacing.sm)
    }
}

// MARK: - Brutalist List Item Row
struct BrutalistListItemRow: View {
    let item: ListItem
    let onToggle: () -> Void
    let onDelete: () -> Void
    var onTap: (() -> Void)? = nil

    @State private var isPressed = false
    @State private var showDeleteConfirm = false

    private static let shortDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        return formatter
    }()

    var body: some View {
        HStack(spacing: BrutalistTheme.Spacing.md) {
            // Brutalist checkbox
            Button(action: onToggle) {
                ZStack {
                    Rectangle()
                        .stroke(
                            item.isCompleted
                                ? BrutalistTheme.success : BrutalistTheme.ink.opacity(0.3),
                            lineWidth: 2
                        )
                        .frame(width: 24, height: 24)

                    if item.isCompleted {
                        Rectangle()
                            .fill(BrutalistTheme.success)
                            .frame(width: 14, height: 14)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.isCompleted ? "Mark \(item.title) as incomplete" : "Mark \(item.title) as complete")
            .accessibilityHint("Double tap to toggle completion status")

            // Content
            VStack(alignment: .leading, spacing: BrutalistTheme.Spacing.xs) {
                Text(item.title)
                    .font(
                        .system(
                            size: 16, weight: item.isCompleted ? .regular : .medium,
                            design: .default)
                    )
                    .strikethrough(item.isCompleted, color: BrutalistTheme.inkTertiary)
                    .foregroundColor(
                        item.isCompleted ? BrutalistTheme.inkTertiary : BrutalistTheme.ink
                    )
                    .lineLimit(2)

                if !item.notes.isEmpty {
                    Text(item.notes)
                        .font(.system(size: 13, weight: .regular, design: .default))
                        .foregroundColor(BrutalistTheme.inkSecondary)
                        .lineLimit(1)
                }

                // Metadata row
                if item.priority == .high || item.expirationDate != nil {
                    HStack(spacing: BrutalistTheme.Spacing.md) {
                        if item.priority == .high && !item.isCompleted {
                            HStack(spacing: BrutalistTheme.Spacing.xs) {
                                Rectangle()
                                    .fill(BrutalistTheme.danger)
                                    .frame(width: 6, height: 6)
                                Text("URGENT")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .tracking(1)
                                    .foregroundColor(BrutalistTheme.danger)
                            }
                        }

                        if let expDate = item.expirationDate, !item.isCompleted {
                            HStack(spacing: BrutalistTheme.Spacing.xs) {
                                Image(systemName: item.isExpired ? "exclamationmark" : "clock")
                                    .font(.system(size: 10, weight: .semibold))
                                Text(expirationText(expDate).uppercased())
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .tracking(0.5)
                            }
                            .foregroundColor(
                                item.isExpired ? BrutalistTheme.danger : BrutalistTheme.inkSecondary
                            )
                        }
                    }
                    .padding(.top, BrutalistTheme.Spacing.xs)
                }
            }

            Spacer(minLength: BrutalistTheme.Spacing.md)

            // Agent status badge
            if item.agentStatus != .none {
                Image(systemName: item.agentStatus.icon)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(agentStatusColor(item.agentStatus))
                    .frame(width: 24, height: 24)
                    .accessibilityLabel("Agent status: \(item.agentStatus.label)")
            }

            // Delete button
            Button(action: onDelete) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(BrutalistTheme.inkTertiary)
                    .frame(width: 32, height: 32)
                    .background(BrutalistTheme.background)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete \(item.title)")
            .accessibilityHint("Double tap to remove this item from the list")
        }
        .padding(.horizontal, BrutalistTheme.Spacing.lg)
        .padding(.vertical, BrutalistTheme.Spacing.md)
        .background(
            Rectangle()
                .fill(BrutalistTheme.surface)
        )
        .overlay(
            Rectangle()
                .fill(item.category.brutalistColor)
                .frame(width: 3),
            alignment: .leading
        )
        .overlay(
            Rectangle()
                .stroke(BrutalistTheme.border, lineWidth: 1)
                .padding(.horizontal, -1)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            onTap?()
        }
    }

    private func agentStatusColor(_ s: AgentStatus) -> Color {
        switch s {
        case .none: return .gray
        case .queued: return .blue
        case .running: return .orange
        case .done: return .green
        case .failed: return .red
        case .cancelled: return .gray
        }
    }

    private func expirationText(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) {
            return "Today"
        } else if Calendar.current.isDateInTomorrow(date) {
            return "Tomorrow"
        } else {
            return Self.shortDateFormatter.string(from: date)
        }
    }
}
