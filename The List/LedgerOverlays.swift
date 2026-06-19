import SwiftUI

// MARK: - Completed Drawer
struct CompletedDrawer: View {
    let items: [ListItem]
    let totalCount: Int
    @Binding var showCompletedItems: Bool
    let stackAnimation: Animation
    let reduceMotion: Bool
    let onDismissInput: () -> Void
    let onToggle: (ListItem) -> Void
    let onDelete: (ListItem) -> Void
    let onClear: () -> Void

    private var background: Color {
        Color(red: 0.247, green: 0.290, blue: 0.243)
    }

    private var foreground: Color {
        Color(red: 0.97, green: 0.98, blue: 0.93)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            drawerHeader

            if showCompletedItems {
                VStack(spacing: 0) {
                    ForEach(items) { item in
                        CompletedDrawerRow(item: item, foreground: foreground.opacity(0.78)) {
                            onToggle(item)
                        } onDelete: {
                            onDelete(item)
                        }
                    }

                    Button("CLEAR DONE", action: onClear)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.2)
                        .foregroundColor(foreground.opacity(0.68))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, BrutalistTheme.Spacing.lg)
                        .padding(.vertical, BrutalistTheme.Spacing.md)
                        .accessibilityLabel("Clear completed items")
                }
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: showCompletedItems ? 300 : 84, alignment: .top)
        .background(completedDrawerFinish)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(foreground.opacity(0.16), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.16), radius: 20, x: 0, y: 9)
        .gesture(
            DragGesture(minimumDistance: 16)
                .onEnded { value in
                    if value.translation.height < -38 {
                        withAnimation(stackAnimation) { showCompletedItems = true }
                    } else if value.translation.height > 48 {
                        withAnimation(stackAnimation) { showCompletedItems = false }
                    }
                }
        )
    }

    private var completedDrawerFinish: some View {
        ZStack {
            background

            LinearGradient(
                colors: [
                    foreground.opacity(0.16),
                    Color.clear,
                    Color.black.opacity(0.18)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            LinearGradient(
                colors: [
                    Color.white.opacity(0.18),
                    Color.clear
                ],
                startPoint: .top,
                endPoint: .center
            )
            .blendMode(.screen)
        }
    }

    private var drawerHeader: some View {
        HStack(alignment: .center) {
            HStack(alignment: .center, spacing: BrutalistTheme.Spacing.md) {
                Image(systemName: showCompletedItems ? "chevron.down.circle.fill" : "chevron.up.circle.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(foreground.opacity(0.84))
                    .frame(width: 38, height: 38)
                    .background(foreground.opacity(0.12))
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text("DONE")
                        .font(.system(size: showCompletedItems ? 18 : 20, weight: .black, design: .default))

                    Text(showCompletedItems ? "COLLAPSE" : "COMPLETED")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.4)
                        .opacity(0.64)
                }
            }

            Spacer()

            Text("\(totalCount)")
                .font(.system(size: showCompletedItems ? 44 : 40, weight: .black, design: .default))
        }
        .foregroundColor(foreground)
        .padding(.horizontal, BrutalistTheme.Spacing.lg)
        .padding(.top, showCompletedItems ? BrutalistTheme.Spacing.md : 14)
        .padding(.bottom, showCompletedItems ? BrutalistTheme.Spacing.sm : 12)
        .background(alignment: .bottomLeading) {
            if !showCompletedItems {
                completedStackStripes
            }
        }
        .frame(height: showCompletedItems ? nil : 84, alignment: .top)
        .contentShape(Rectangle())
        .onTapGesture {
            onDismissInput()
            withAnimation(stackAnimation) {
                showCompletedItems.toggle()
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Done, \(showCompletedItems ? "collapse" : "expand"), \(items.count) completed")
    }

    private var completedStackStripes: some View {
        VStack(alignment: .leading, spacing: 5) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(foreground.opacity(0.22))
                .frame(width: 76, height: 4)

            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(foreground.opacity(0.14))
                .frame(width: 112, height: 4)
        }
        .padding(.leading, BrutalistTheme.Spacing.lg)
        .padding(.bottom, 11)
    }
}


// MARK: - Category Picker
struct CategoryPickerOverlay: View {
    let groupedActiveItems: [ListCategory: [ListItem]]
    let selectedCategory: ListCategory
    let stackAnimation: Animation
    let onSelectCategory: (ListCategory) -> Void
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.22)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(stackAnimation) {
                        onDismiss()
                    }
                }

            VStack(spacing: 0) {
                Spacer()

                VStack(alignment: .leading, spacing: BrutalistTheme.Spacing.md) {
                    Capsule()
                        .fill(BrutalistTheme.ink.opacity(0.18))
                        .frame(width: 46, height: 5)
                        .frame(maxWidth: .infinity)
                        .padding(.top, BrutalistTheme.Spacing.sm)

                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("CATEGORY STACK")
                                .font(.system(size: 12, weight: .black, design: .monospaced))
                                .tracking(1.7)
                                .foregroundColor(BrutalistTheme.ink)

                            Text("PICK WHERE NEXT ITEM LANDS")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .tracking(1)
                                .foregroundColor(BrutalistTheme.inkTertiary)
                        }

                        Spacer()

                        Button {
                            withAnimation(stackAnimation) {
                                onDismiss()
                            }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 25, weight: .bold))
                                .foregroundColor(BrutalistTheme.ink.opacity(0.62))
                                .frame(width: 38, height: 38)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Close")
                    }

                    VStack(spacing: BrutalistTheme.Spacing.sm) {
                        ForEach(ListCategory.allCases, id: \.self) { category in
                            categoryPickerStackCard(category)
                        }
                    }
                }
                .padding(BrutalistTheme.Spacing.md)
                .background(BrutalistTheme.background)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .stroke(BrutalistTheme.ink.opacity(0.14), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.20), radius: 28, x: 0, y: 14)
                .padding(.horizontal, BrutalistTheme.Spacing.lg)
                .padding(.bottom, BrutalistTheme.Spacing.lg)
            }
        }
    }

    private func categoryPickerStackCard(_ category: ListCategory) -> some View {
        let categoryItems = groupedActiveItems[category] ?? []
        let foreground = category.walletForegroundColor
        let secondary = foreground.opacity(category.walletUsesLightText ? 0.68 : 0.58)
        let isSelected = selectedCategory == category

        return HStack(spacing: BrutalistTheme.Spacing.md) {
            Image(systemName: category.icon)
                .font(.system(size: 17, weight: .black))
                .foregroundColor(foreground)
                .frame(width: 34, height: 34)
                .background(foreground.opacity(category.walletUsesLightText ? 0.16 : 0.11))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(category.rawValue)
                    .font(.system(size: 18, weight: .black, design: .default))
                    .foregroundColor(foreground)

                Text(categoryItems.isEmpty ? "EMPTY STACK" : "\(categoryItems.count) ACTIVE")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundColor(secondary)
            }

            Spacer(minLength: BrutalistTheme.Spacing.sm)

            Text("\(categoryItems.count)")
                .font(.system(size: 34, weight: .black, design: .default))
                .foregroundColor(foreground)
                .minimumScaleFactor(0.75)

            if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(foreground)
                    .padding(.leading, 2)
            }
        }
        .padding(.horizontal, BrutalistTheme.Spacing.md)
        .frame(maxWidth: .infinity)
        .frame(height: 62)
        .background(realisticCardBackground(for: category))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(walletCardChrome(for: category, cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.black.opacity(category.walletUsesLightText ? 0.16 : 0.08), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(isSelected ? 0.18 : 0.10), radius: isSelected ? 14 : 8, x: 0, y: isSelected ? 8 : 4)
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onTapGesture {
            withAnimation(stackAnimation) {
                onSelectCategory(category)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(category.rawValue), \(categoryItems.count) active")
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityAction {
            withAnimation(stackAnimation) {
                onSelectCategory(category)
            }
        }
    }
}
