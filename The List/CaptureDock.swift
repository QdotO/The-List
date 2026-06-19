import SwiftUI

// MARK: - Capture Dock
struct CaptureDock: View {
    @Binding var inputText: String
    let selectedCategory: ListCategory
    let resolvedCategory: ListCategory
    let suggestedCategory: ListCategory?
    let canSubmit: Bool
    let needsCategoryConfirmation: Bool
    var isInputFocused: FocusState<Bool>.Binding
    let onToggleCategoryPicker: () -> Void
    let onUseSuggestion: (ListCategory) -> Void
    let onKeepCurrent: (ListCategory) -> Void
    let onSubmit: () -> Void

    private var foreground: Color {
        resolvedCategory.walletForegroundColor
    }

    private var secondaryForeground: Color {
        foreground.opacity(resolvedCategory.walletUsesLightText ? 0.70 : 0.58)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: BrutalistTheme.Spacing.sm) {
            targetRow

            if let suggestedCategory {
                CategorySuggestionRow(
                    suggestedCategory: suggestedCategory,
                    selectedCategory: selectedCategory,
                    onUseSuggestion: onUseSuggestion,
                    onKeepCurrent: onKeepCurrent
                )
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            HStack(alignment: .center, spacing: BrutalistTheme.Spacing.sm) {
                categoryButton
                textInput
                submitButton
            }

            if isInputFocused.wrappedValue && inputText.count > 50 {
                Text("\(inputText.count)/500")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(inputText.count > 450 ? BrutalistTheme.warning : BrutalistTheme.inkTertiary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.horizontal, BrutalistTheme.Spacing.md)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .padding(.horizontal, BrutalistTheme.Spacing.md)
        .padding(.top, BrutalistTheme.Spacing.sm)
        .padding(.bottom, BrutalistTheme.Spacing.sm + 4)
        .background(
            BrutalistTheme.background
                .shadow(color: Color.black.opacity(0.10), radius: 18, x: 0, y: -8)
        )
    }

    private var targetRow: some View {
        HStack(spacing: BrutalistTheme.Spacing.sm) {
            Button(action: onToggleCategoryPicker) {
                HStack(spacing: 6) {
                    Image(systemName: resolvedCategory.icon)
                        .font(.system(size: 11, weight: .black))

                    Text("Save to: \(resolvedCategory.rawValue)")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .tracking(0.8)
                        .lineLimit(1)

                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 8, weight: .black))
                }
                .foregroundColor(BrutalistTheme.ink)
                .padding(.horizontal, 12)
                .frame(minHeight: 36)
                .background(BrutalistTheme.surface)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(BrutalistTheme.ink.opacity(0.10), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Save target \(resolvedCategory.rawValue)")

            Spacer(minLength: BrutalistTheme.Spacing.sm)

            if needsCategoryConfirmation {
                Text("CHOOSE TARGET")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .tracking(1.1)
                    .foregroundColor(BrutalistTheme.warning)
            }
        }
        .padding(.horizontal, 2)
    }

    private var categoryButton: some View {
        Button(action: onToggleCategoryPicker) {
            ZStack(alignment: .bottomTrailing) {
                Image(systemName: selectedCategory.icon)
                    .font(.system(size: 21, weight: .black))
                    .foregroundColor(selectedCategory.walletForegroundColor)
                    .frame(width: 42, height: 42)
                    .background(selectedCategory.walletForegroundColor.opacity(selectedCategory.walletUsesLightText ? 0.16 : 0.11))
                    .clipShape(Circle())

                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8, weight: .black))
                    .foregroundColor(selectedCategory.walletForegroundColor.opacity(selectedCategory.walletUsesLightText ? 0.70 : 0.58))
                    .frame(width: 20, height: 20)
                    .background(selectedCategory.walletForegroundColor.opacity(selectedCategory.walletUsesLightText ? 0.14 : 0.10))
                    .clipShape(Circle())
            }
            .frame(width: 70, height: 62)
            .background(realisticCardBackground(for: selectedCategory))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(walletCardChrome(for: selectedCategory, cornerRadius: 18))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.black.opacity(selectedCategory.walletUsesLightText ? 0.16 : 0.08), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.12), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Choose category, \(selectedCategory.rawValue)")
    }

    private var textInput: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("ADD TO \(resolvedCategory.rawValue.uppercased())")
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .tracking(1.1)
                .foregroundColor(BrutalistTheme.inkTertiary)

            TextField(
                "", text: $inputText,
                prompt: Text("Write item")
                    .foregroundColor(BrutalistTheme.inkTertiary),
                axis: .vertical
            )
            .font(.system(size: 17, weight: .semibold, design: .default))
            .foregroundColor(BrutalistTheme.ink)
            .lineLimit(1...4)
            .textFieldStyle(.plain)
            .focused(isInputFocused)
            .submitLabel(.send)
            .onSubmit(onSubmit)
            .onChange(of: inputText) { _, newValue in
                if newValue.count > 500 {
                    inputText = String(newValue.prefix(500))
                }
            }
            .accessibilityLabel("New item")
            .accessibilityHint("Adds item to \(resolvedCategory.rawValue)")
        }
        .padding(.horizontal, BrutalistTheme.Spacing.md)
        .frame(minHeight: 62)
        .background(BrutalistTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(
                    isInputFocused.wrappedValue ? BrutalistTheme.ink.opacity(0.32) : BrutalistTheme.ink.opacity(0.08),
                    lineWidth: isInputFocused.wrappedValue ? 1.5 : 1
                )
        )
        .shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 5)
    }

    private var submitButton: some View {
        Button(action: onSubmit) {
            Image(systemName: needsCategoryConfirmation ? "exclamationmark" : "arrow.up")
                .font(.system(size: 17, weight: .black))
                .foregroundColor(canSubmit ? foreground : BrutalistTheme.inkTertiary)
                .frame(width: 54, height: 62)
                .background {
                    if canSubmit {
                        realisticCardBackground(for: resolvedCategory)
                    } else {
                        BrutalistTheme.ink.opacity(0.06)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    if canSubmit {
                        walletCardChrome(for: resolvedCategory, cornerRadius: 18)
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.black.opacity(canSubmit ? 0.10 : 0.06), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(!canSubmit)
        .shadow(color: Color.black.opacity(canSubmit ? 0.12 : 0.04), radius: canSubmit ? 10 : 4, x: 0, y: canSubmit ? 5 : 2)
        .animation(.easeOut(duration: 0.18), value: canSubmit)
        .accessibilityLabel(
            needsCategoryConfirmation
                ? "Choose suggested category or keep current target before adding item"
                : "Add item to \(resolvedCategory.rawValue)"
        )
    }
}

private struct CategorySuggestionRow: View {
    let suggestedCategory: ListCategory
    let selectedCategory: ListCategory
    let onUseSuggestion: (ListCategory) -> Void
    let onKeepCurrent: (ListCategory) -> Void

    var body: some View {
        HStack(spacing: BrutalistTheme.Spacing.sm) {
            Label("Suggested: \(suggestedCategory.rawValue)", systemImage: "sparkles")
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .tracking(0.8)
                .foregroundColor(BrutalistTheme.ink)
                .lineLimit(1)

            Spacer(minLength: BrutalistTheme.Spacing.sm)

            Button("Use \(suggestedCategory.rawValue)") {
                onUseSuggestion(suggestedCategory)
            }
            .font(.system(size: 10, weight: .black, design: .monospaced))
            .buttonStyle(.plain)
            .foregroundColor(suggestedCategory.walletForegroundColor)
            .padding(.horizontal, 10)
            .frame(minHeight: 34)
            .background(realisticCardBackground(for: suggestedCategory))
            .clipShape(Capsule())
            .overlay(walletCardChrome(for: suggestedCategory, cornerRadius: 17))

            Button("Keep \(selectedCategory.rawValue)") {
                onKeepCurrent(suggestedCategory)
            }
            .font(.system(size: 10, weight: .black, design: .monospaced))
            .buttonStyle(.plain)
            .foregroundColor(BrutalistTheme.ink)
            .padding(.horizontal, 10)
            .frame(minHeight: 34)
            .background(BrutalistTheme.surface)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(BrutalistTheme.ink.opacity(0.12), lineWidth: 1)
            )
        }
        .padding(.horizontal, BrutalistTheme.Spacing.sm)
        .padding(.vertical, 8)
        .background(BrutalistTheme.warning.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityLabel("Suggested category \(suggestedCategory.rawValue). Choose Use \(suggestedCategory.rawValue) or Keep \(selectedCategory.rawValue).")
    }
}
