import SwiftUI

struct LedgerHeaderView: View {
    let activeCount: Int
    let safeAreaTop: CGFloat
    let onOpenAgentSettings: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("The List")
                        .font(.system(size: 32, weight: .black, design: .default))
                        .foregroundColor(BrutalistTheme.ink)

                    Text(Date.now.formatted(.dateTime.month(.wide).day()))
                        .font(.system(size: 20, weight: .bold, design: .default))
                        .foregroundColor(BrutalistTheme.inkTertiary)
                }

                Spacer()

                HStack(spacing: BrutalistTheme.Spacing.sm) {
                    VStack(alignment: .trailing, spacing: BrutalistTheme.Spacing.xs) {
                        Text("\(activeCount)")
                            .font(.system(size: 32, weight: .black, design: .monospaced))
                            .foregroundColor(BrutalistTheme.ink)

                        Text("ACTIVE")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1.6)
                            .foregroundColor(BrutalistTheme.inkTertiary)
                    }

                    Button {
                        onOpenAgentSettings()
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(BrutalistTheme.ink)
                            .frame(width: 38, height: 38)
                            .background(BrutalistTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(BrutalistTheme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Agent settings")
                }
            }
            .padding(.horizontal, BrutalistTheme.Spacing.lg)
            .padding(.top, max(BrutalistTheme.Spacing.md, safeAreaTop - 24))
            .padding(.bottom, BrutalistTheme.Spacing.xs)
        }
        .background(BrutalistTheme.background)
    }

}
