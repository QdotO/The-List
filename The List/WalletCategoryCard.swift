import SwiftUI

// MARK: - Wallet Stack
struct WalletStackView: View {
    let activeItems: [ListItem]
    let groupedActiveItems: [ListCategory: [ListItem]]
    let expandedCategory: ListCategory?
    let didRevealStacks: Bool
    let reduceMotion: Bool
    let ambientPhase: Bool
    let onSelectCategory: (ListCategory) -> Void
    let onCategoryDrag: (ListCategory, DragGesture.Value) -> Void
    let onToggle: (ListItem) -> Void
    let onDelete: (ListItem) -> Void
    let onDetail: (ListItem) -> Void

    var body: some View {
        GeometryReader { proxy in
            let categories = ListCategory.allCases
            let reveal: CGFloat = 66
            let collapsedHeight: CGFloat = 132
            let expandedHeight = max(430, proxy.size.height - 18)
            let selectedIndex = expandedCategory.flatMap { categories.firstIndex(of: $0) }

            ZStack(alignment: .bottom) {
                ForEach(Array(categories.enumerated()), id: \.element) { index, category in
                    let categoryItems = groupedActiveItems[category] ?? []
                    let isExpanded = expandedCategory == category
                    let cardHeight = isExpanded ? expandedHeight : collapsedHeight

                    WalletCategoryCard(
                        category: category,
                        items: categoryItems,
                        isFirstRunEmpty: activeItems.isEmpty,
                        isExpanded: isExpanded,
                        isDimmed: expandedCategory != nil && !isExpanded,
                        stackIndex: index,
                        ambientPhase: ambientPhase,
                        reduceMotion: reduceMotion,
                        onHeaderTap: { onSelectCategory(category) },
                        onHeaderDrag: { onCategoryDrag(category, $0) },
                        onToggle: onToggle,
                        onDelete: onDelete,
                        onDetail: onDetail
                    )
                    .frame(height: cardHeight)
                    .accessibilityHidden(selectedIndex == nil)
                    .offset(
                        y: stackOffset(
                            index: index,
                            selectedIndex: selectedIndex,
                            containerHeight: proxy.size.height,
                            expandedHeight: expandedHeight,
                            collapsedHeight: collapsedHeight,
                            reveal: reveal
                        ) + stackRevealOffset(index: index)
                    )
                    .scaleEffect(didRevealStacks ? 1 : (reduceMotion ? 1 : 0.94), anchor: .bottom)
                    .opacity(didRevealStacks ? 1 : (reduceMotion ? 1 : 0))
                    .animation(stackRevealAnimation(index: index, count: categories.count), value: didRevealStacks)
                    .zIndex(stackZIndex(index: index, selectedIndex: selectedIndex))
                }

                if selectedIndex == nil {
                    ForEach(Array(categories.enumerated()), id: \.element) { index, category in
                        collapsedCategoryHitTarget(
                            category: category,
                            index: index,
                            categories: categories,
                            containerHeight: proxy.size.height,
                            collapsedHeight: collapsedHeight
                        )
                        .zIndex(1_000 + Double(index))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
    }

    private func stackOffset(
        index: Int,
        selectedIndex: Int?,
        containerHeight: CGFloat,
        expandedHeight: CGFloat,
        collapsedHeight: CGFloat,
        reveal: CGFloat
    ) -> CGFloat {
        guard let selectedIndex else {
            let maxDepth = CGFloat(max(ListCategory.allCases.count - 1, 1))
            let topInset: CGFloat = 8
            let bottomInset: CGFloat = 8
            let availableTravel = max(0, containerHeight - collapsedHeight - topInset - bottomInset)
            let deckReveal = availableTravel / maxDepth
            let cardTop = topInset + CGFloat(index) * deckReveal
            return cardTop + collapsedHeight - containerHeight
        }

        let expandedTop: CGFloat = 24
        let selectedOffset = expandedTop + expandedHeight - containerHeight

        if index == selectedIndex {
            return selectedOffset
        }

        if index < selectedIndex {
            let distance = CGFloat(selectedIndex - index)
            let aboveTop = max(0, expandedTop - min(distance, 2) * 16)
            return aboveTop + collapsedHeight - containerHeight
        }

        let belowIndex = min(CGFloat(index - selectedIndex), 2)
        let belowTop = expandedTop + expandedHeight - 62 + belowIndex * 48
        return belowTop + collapsedHeight - containerHeight
    }

    private func stackZIndex(index: Int, selectedIndex: Int?) -> Double {
        guard let selectedIndex else {
            return Double(index)
        }

        if index == selectedIndex {
            return 100
        }

        if index > selectedIndex {
            return 120 + Double(index)
        }

        return Double(index)
    }

    private func stackRevealOffset(index: Int) -> CGFloat {
        guard !didRevealStacks, !reduceMotion else { return 0 }
        return CGFloat(ListCategory.allCases.count - index) * 32 + 170
    }

    private func collapsedCardTop(
        index: Int,
        categoryCount: Int,
        containerHeight: CGFloat,
        collapsedHeight: CGFloat
    ) -> CGFloat {
        let maxDepth = CGFloat(max(categoryCount - 1, 1))
        let topInset: CGFloat = 8
        let bottomInset: CGFloat = 8
        let availableTravel = max(0, containerHeight - collapsedHeight - topInset - bottomInset)
        let deckReveal = availableTravel / maxDepth
        return topInset + CGFloat(index) * deckReveal
    }

    private func collapsedHitFrame(
        index: Int,
        categoryCount: Int,
        containerHeight: CGFloat,
        collapsedHeight: CGFloat
    ) -> (top: CGFloat, height: CGFloat) {
        let currentTop = collapsedCardTop(
            index: index,
            categoryCount: categoryCount,
            containerHeight: containerHeight,
            collapsedHeight: collapsedHeight
        )
        let nextTop = index < categoryCount - 1
            ? collapsedCardTop(
                index: index + 1,
                categoryCount: categoryCount,
                containerHeight: containerHeight,
                collapsedHeight: collapsedHeight
            )
            : min(containerHeight, currentTop + collapsedHeight)
        let top = max(0, currentTop - 6)
        let bottom = min(containerHeight, nextTop + 6)
        return (top, max(60, bottom - top))
    }

    private func collapsedCategoryHitTarget(
        category: ListCategory,
        index: Int,
        categories: [ListCategory],
        containerHeight: CGFloat,
        collapsedHeight: CGFloat
    ) -> some View {
        let frame = collapsedHitFrame(
            index: index,
            categoryCount: categories.count,
            containerHeight: containerHeight,
            collapsedHeight: collapsedHeight
        )

        return Rectangle()
            .fill(Color.black.opacity(0.001))
            .frame(maxWidth: .infinity)
            .frame(height: frame.height)
            .contentShape(Rectangle())
            .onTapGesture {
                onSelectCategory(category)
            }
            .offset(y: frame.top + frame.height - containerHeight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(category.rawValue), \(groupedActiveItems[category]?.count ?? 0) active")
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Double tap to expand")
            .accessibilityAction {
                onSelectCategory(category)
            }
    }

    private func stackRevealAnimation(index: Int, count: Int) -> Animation {
        if reduceMotion {
            return .easeOut(duration: 0.16)
        }

        let delay = Double(count - 1 - index) * 0.045
        return .spring(response: 0.56, dampingFraction: 0.76).delay(delay)
    }
}

// MARK: - Wallet Category Card
struct WalletCategoryCard: View {
    let category: ListCategory
    let items: [ListItem]
    let isFirstRunEmpty: Bool
    let isExpanded: Bool
    let isDimmed: Bool
    let stackIndex: Int
    let ambientPhase: Bool
    let reduceMotion: Bool
    var onHeaderTap: () -> Void = {}
    var onHeaderDrag: (DragGesture.Value) -> Void = { _ in }
    let onToggle: (ListItem) -> Void
    let onDelete: (ListItem) -> Void
    let onDetail: (ListItem) -> Void

    private var foreground: Color {
        category.walletForegroundColor
    }

    private var secondary: Color {
        foreground.opacity(category.walletUsesLightText ? 0.68 : 0.58)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            if isExpanded {
                expandedContent
                    .transition(.opacity)
            } else {
                collapsedPreview
                    .transition(.opacity)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .background(realisticCardBackground(for: category))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(walletCardChrome(for: category, cornerRadius: 22))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.black.opacity(category.walletUsesLightText ? 0.16 : 0.08), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(isExpanded ? 0.24 : 0.15), radius: isExpanded ? 28 : 15, x: 0, y: isExpanded ? 16 : 8)
        .shadow(color: category.brutalistColor.opacity(isExpanded ? 0.18 : 0.10), radius: isExpanded ? 18 : 10, x: 0, y: 8)
        .rotation3DEffect(
            .degrees(ambientTiltDegrees),
            axis: (x: 1, y: -0.16, z: 0),
            anchor: .bottom,
            perspective: 0.78
        )
        .opacity(isDimmed ? 0.86 : 1)
    }

    private var ambientTiltDegrees: Double {
        guard !reduceMotion, !isExpanded else { return 0 }
        let base = Double(stackIndex) * 0.16
        return ambientPhase ? 0.75 + base : -0.45 + base
    }

    private var header: some View {
        HStack(alignment: .top, spacing: BrutalistTheme.Spacing.md) {
            Image(systemName: category.icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(foreground)
                .frame(width: 34, height: 34)
                .background(foreground.opacity(category.walletUsesLightText ? 0.16 : 0.11))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(category.rawValue)
                    .font(.system(size: 24, weight: .black, design: .default))
                    .foregroundColor(foreground)

                Text(items.isEmpty ? "EMPTY STACK" : "\(items.count) ACTIVE")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.4)
                    .foregroundColor(secondary)
            }

            Spacer()

            Text("\(items.count)")
                .font(.system(size: 52, weight: .black, design: .default))
                .foregroundColor(foreground)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, BrutalistTheme.Spacing.lg)
        .padding(.top, BrutalistTheme.Spacing.md)
        .padding(.bottom, BrutalistTheme.Spacing.sm)
        .contentShape(Rectangle())
        .onTapGesture(perform: onHeaderTap)
        .gesture(
            DragGesture(minimumDistance: 16)
                .onEnded(onHeaderDrag)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(category.rawValue), \(items.count) active")
        .accessibilityAddTraits(isExpanded ? [.isSelected, .isButton] : .isButton)
        .accessibilityHint(isExpanded ? "Double tap to collapse" : "Double tap to expand")
        .accessibilityAction(named: isExpanded ? "Collapse" : "Expand") {
            onHeaderTap()
        }
    }

    private var collapsedPreview: some View {
        HStack(spacing: BrutalistTheme.Spacing.sm) {
            ForEach(items.prefix(2)) { item in
                Text(item.title)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .lineLimit(1)
                    .foregroundColor(secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(foreground.opacity(category.walletUsesLightText ? 0.14 : 0.10))
                    .clipShape(Capsule())
            }

            if items.isEmpty {
                Text("TAP TO OPEN")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1)
                    .foregroundColor(secondary)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, BrutalistTheme.Spacing.lg)
        .padding(.bottom, BrutalistTheme.Spacing.md)
    }

    private var expandedContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle()
                .fill(foreground.opacity(category.walletUsesLightText ? 0.18 : 0.14))
                .frame(height: 1)
                .padding(.horizontal, BrutalistTheme.Spacing.lg)

            if items.isEmpty {
                VStack(alignment: .leading, spacing: BrutalistTheme.Spacing.md) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(isFirstRunEmpty ? "START HERE" : "NO ITEMS YET")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .tracking(1.4)
                            .foregroundColor(foreground)

                        Text(isFirstRunEmpty ? "One line. Pick stack below. Send." : "Add field below will throw next item into this stack.")
                            .font(.system(size: 15, weight: .medium, design: .default))
                            .foregroundColor(secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if isFirstRunEmpty {
                        VStack(alignment: .leading, spacing: BrutalistTheme.Spacing.sm) {
                            Label("Buy milk today", systemImage: "arrow.down.left")
                            Label("Fix sink urgent", systemImage: "arrow.down.left")
                            Label("Note: gift idea", systemImage: "arrow.down.left")
                        }
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(foreground)
                        .padding(BrutalistTheme.Spacing.md)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(foreground.opacity(category.walletUsesLightText ? 0.12 : 0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
                .padding(BrutalistTheme.Spacing.lg)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 0) {
                        ForEach(items) { item in
                            WalletStackItemRow(
                                item: item,
                                foreground: foreground,
                                secondary: secondary,
                                usesLightText: category.walletUsesLightText,
                                onToggle: { onToggle(item) },
                                onDelete: { onDelete(item) },
                                onDetail: { onDetail(item) }
                            )

                            if item.id != items.last?.id {
                                Rectangle()
                                    .fill(foreground.opacity(category.walletUsesLightText ? 0.16 : 0.12))
                                    .frame(height: 1)
                                    .padding(.leading, BrutalistTheme.Spacing.lg)
                            }
                        }
                    }
                    .padding(.bottom, BrutalistTheme.Spacing.xl)
                }
            }
        }
    }
}
