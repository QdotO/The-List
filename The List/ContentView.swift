//
//  ContentView.swift
//  The List
//
//  Created by Quincy Obeng on 12/4/25.
//

import SwiftData
import SwiftUI

private enum WalletCardPrototypeFlags {
    static var chromeWashEnabled: Bool {
        !ProcessInfo.processInfo.arguments.contains("-DisableWalletChromeWash")
    }
}

// MARK: - Neo-Brutalist Design System
struct BrutalistTheme {
    // Core Colors - High contrast monochromatic with strategic accent
    static let background = Color(red: 0.98, green: 0.97, blue: 0.95)  // Warm off-white
    static let surface = Color.white
    static let ink = Color(red: 0.08, green: 0.08, blue: 0.1)  // Deep charcoal
    static let inkSecondary = Color(red: 0.4, green: 0.4, blue: 0.42)
    static let inkTertiary = Color(red: 0.65, green: 0.65, blue: 0.67)

    // Accent - Purple/Blue gradient for emphasis
    static let accentPrimary = Color(red: 0.38, green: 0.22, blue: 0.85)
    static let accentSecondary = Color(red: 0.25, green: 0.42, blue: 0.95)
    static let accentGradient = LinearGradient(
        colors: [accentPrimary, accentSecondary],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // Functional colors
    static let success = Color(red: 0.18, green: 0.72, blue: 0.45)
    static let warning = Color(red: 0.95, green: 0.65, blue: 0.15)
    static let danger = Color(red: 0.92, green: 0.28, blue: 0.28)

    // Shadows - Brutalist sharp shadows
    static let shadowSmall = Color.black.opacity(0.08)
    static let shadowMedium = Color.black.opacity(0.12)
    static let shadowLarge = Color.black.opacity(0.18)

    // Border
    static let border = Color.black.opacity(0.12)
    static let borderStrong = Color.black

    // Spacing System
    struct Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 48
    }

    // Corner Radius - Minimal for brutalist feel
    struct Radius {
        static let none: CGFloat = 0
        static let sm: CGFloat = 4
        static let md: CGFloat = 8
        static let lg: CGFloat = 16
    }
}

// MARK: - Brutalist Card Modifier
struct BrutalistCard: ViewModifier {
    var elevation: CardElevation = .medium
    var hasBorder: Bool = false

    enum CardElevation {
        case flat, low, medium, high

        var shadowOffset: CGFloat {
            switch self {
            case .flat: return 0
            case .low: return 2
            case .medium: return 4
            case .high: return 8
            }
        }

        var shadowOpacity: Double {
            switch self {
            case .flat: return 0
            case .low: return 0.06
            case .medium: return 0.1
            case .high: return 0.15
            }
        }
    }

    func body(content: Content) -> some View {
        content
            .background(BrutalistTheme.surface)
            .overlay(
                Rectangle()
                    .stroke(
                        hasBorder ? BrutalistTheme.borderStrong : .clear,
                        lineWidth: hasBorder ? 2 : 0)
            )
            .shadow(
                color: Color.black.opacity(elevation.shadowOpacity),
                radius: 0,
                x: 0,
                y: elevation.shadowOffset
            )
    }
}

extension View {
    func brutalistCard(elevation: BrutalistCard.CardElevation = .medium, hasBorder: Bool = false)
        -> some View
    {
        modifier(BrutalistCard(elevation: elevation, hasBorder: hasBorder))
    }
}

// MARK: - Main Content View
struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Query private var activeItems: [ListItem]
    @Query private var completedItems: [ListItem]

    private let inputParser = ListItemInputParser()
    private static let activeQueryLimit = 300
    private static let completedPreviewLimit = 4

    @State private var inputText: String = ""
    @State private var selectedCategory: ListCategory = .todo
    @State private var expandedCategory: ListCategory?
    @State private var didSeedSelectedCategory = false
    @State private var didRevealStacks = false
    @State private var showCompletedItems = false
    @State private var showingCategoryPicker = false
    @State private var showingAgentSettings = false
    @State private var detailItem: ListItem?
    @State private var completedItemCount = 0
    @State private var throwPreview: ThrowPreview?
    @State private var throwPreviewIsFlying = false
    @State private var ambientPhase = false
    @FocusState private var isInputFocused: Bool

    init() {
        var activeDescriptor = FetchDescriptor<ListItem>(
            predicate: #Predicate { !$0.isCompleted && $0.deletedAt == nil },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        activeDescriptor.fetchLimit = Self.activeQueryLimit

        var completedDescriptor = FetchDescriptor<ListItem>(
            predicate: #Predicate { $0.isCompleted && $0.deletedAt == nil },
            sortBy: [SortDescriptor(\.completedAt, order: .reverse)]
        )
        completedDescriptor.fetchLimit = Self.completedPreviewLimit

        _activeItems = Query(activeDescriptor)
        _completedItems = Query(completedDescriptor)
    }

    var groupedActiveItems: [ListCategory: [ListItem]] {
        Dictionary(grouping: activeItems, by: { $0.category })
    }

    private var reduceMotion: Bool {
        systemReduceMotion || ProcessInfo.processInfo.environment["THE_LIST_REDUCE_MOTION"] == "1"
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                BrutalistTheme.background
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    headerView(safeAreaTop: geometry.safeAreaInsets.top)
                    WalletStackView(
                        activeItems: activeItems,
                        groupedActiveItems: groupedActiveItems,
                        expandedCategory: expandedCategory,
                        didRevealStacks: didRevealStacks,
                        reduceMotion: reduceMotion,
                        ambientPhase: ambientPhase,
                        onSelectCategory: selectCategory,
                        onCategoryDrag: handleCategoryDrag,
                        onToggle: toggleComplete,
                        onDelete: deleteItem,
                        onDetail: { detailItem = $0 }
                    )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .layoutPriority(1)
                        .padding(.horizontal, BrutalistTheme.Spacing.md)
                        .padding(.bottom, BrutalistTheme.Spacing.sm)
                        .offset(y: 0)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            isInputFocused = false
                        }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .allowsHitTesting(!showingCategoryPicker)

                if showingCategoryPicker {
                    categoryPickerOverlay
                        .transition(.opacity)
                        .zIndex(240)
                }

                if let throwPreview {
                    throwPreviewView(throwPreview, geometry: geometry)
                        .zIndex(210)
                        .allowsHitTesting(false)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bottomDockView
            }
        }
        .animation(stackAnimation, value: expandedCategory)
        .animation(stackAnimation, value: showCompletedItems)
        .animation(.easeOut(duration: 0.22), value: isInputFocused)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: showingCategoryPicker)
        .sheet(isPresented: $showingAgentSettings) {
            AgentSettingsView()
        }
        .sheet(item: $detailItem) { item in
            AgentItemDetailView(item: item)
        }
        .onAppear {
            seedSelectedCategory()
            refreshCompletedSummary()
            startStackReveal()
            startAmbientMotion()
        }
        .onChange(of: completedItems.count) { _, _ in
            refreshCompletedSummary()
        }
    }

    private var bottomDockView: some View {
        VStack(spacing: 0) {
            if completedItemCount > 0 {
                CompletedDrawer(
                    items: completedItems,
                    totalCount: completedItemCount,
                    showCompletedItems: $showCompletedItems,
                    stackAnimation: stackAnimation,
                    reduceMotion: reduceMotion,
                    onDismissInput: { isInputFocused = false },
                    onToggle: toggleComplete,
                    onDelete: deleteItem,
                    onClear: clearCompleted
                )
                    .padding(.horizontal, BrutalistTheme.Spacing.md)
                    .padding(.bottom, BrutalistTheme.Spacing.sm)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }

            AddItemBar(
                inputText: $inputText,
                selectedCategory: selectedCategory,
                isInputFocused: $isInputFocused,
                onToggleCategoryPicker: toggleCategoryPicker,
                onSubmit: addItemFromInput
            )
                .background(BrutalistTheme.background)
        }
        .background(BrutalistTheme.background)
        .zIndex(120)
    }

    private var stackAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.18) : .spring(response: 0.42, dampingFraction: 0.82)
    }

    private func throwPreviewView(_ preview: ThrowPreview, geometry: GeometryProxy) -> some View {
        let foreground = preview.category.walletForegroundColor
        let x = geometry.size.width - 92
        let startY = max(geometry.size.height - 96, 0)
        let endY = max(geometry.size.height * 0.30, 120)

        return HStack(spacing: 8) {
            Image(systemName: preview.category.icon)
                .font(.system(size: 13, weight: .black))
                .foregroundColor(foreground)
                .frame(width: 26, height: 26)
                .background(foreground.opacity(preview.category.walletUsesLightText ? 0.18 : 0.12))
                .clipShape(Circle())

            Text(preview.title)
                .font(.system(size: 12, weight: .black, design: .default))
                .foregroundColor(foreground)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .frame(width: 154, height: 46, alignment: .leading)
        .background(realisticCardBackground(for: preview.category))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(walletCardChrome(for: preview.category, cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(preview.category.walletUsesLightText ? 0.22 : 0.34), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.24), radius: 18, x: 0, y: 10)
        .position(x: x, y: throwPreviewIsFlying ? endY : startY)
        .rotationEffect(.degrees(throwPreviewIsFlying ? -10 : 0), anchor: .center)
        .scaleEffect(throwPreviewIsFlying ? 0.76 : 1)
        .opacity(throwPreviewIsFlying ? 0 : 1)
    }

    // MARK: - Kinetic Wallet Header
    private func headerView(safeAreaTop: CGFloat) -> some View {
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
                        Text("\(activeItems.count)")
                            .font(.system(size: 32, weight: .black, design: .monospaced))
                            .foregroundColor(BrutalistTheme.ink)

                        Text("ACTIVE")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1.6)
                            .foregroundColor(BrutalistTheme.inkTertiary)
                    }

                    Button {
                        showingAgentSettings = true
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

    // MARK: - Category Picker
    private var categoryPickerOverlay: some View {
        ZStack {
            Color.black.opacity(0.22)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(stackAnimation) {
                        showingCategoryPicker = false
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
                                showingCategoryPicker = false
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
                selectedCategory = category
                expandedCategory = category
                showingCategoryPicker = false
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(category.rawValue), \(categoryItems.count) active")
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityAction {
            withAnimation(stackAnimation) {
                selectedCategory = category
                expandedCategory = category
                showingCategoryPicker = false
            }
        }
    }

    // MARK: - Helper Functions
    private func toggleCategoryPicker() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            showingCategoryPicker.toggle()
        }
    }

    private func addItemFromInput() {
        guard !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        let parsedItem = inputParser.parse(inputText)
        let destinationCategory = parsedItem.category ?? selectedCategory
        let previewTitle = parsedItem.title

        withAnimation(reduceMotion ? .easeOut(duration: 0.18) : .spring(response: 0.34, dampingFraction: 0.72)) {
            let newItem = ListItem(
                title: parsedItem.title,
                notes: parsedItem.notes,
                category: destinationCategory,
                priority: parsedItem.priority,
                expirationType: parsedItem.expirationType,
                expirationDate: parsedItem.expirationDate
            )
            modelContext.insert(newItem)
            inputText = ""
            selectedCategory = destinationCategory
            expandedCategory = destinationCategory
        }

        isInputFocused = false
        launchThrowPreview(title: previewTitle, category: destinationCategory)

        let generator = UIImpactFeedbackGenerator(style: .rigid)
        generator.impactOccurred()
    }

    private func toggleComplete(_ item: ListItem) {
        withAnimation(reduceMotion ? .easeOut(duration: 0.16) : .spring(response: 0.35, dampingFraction: 0.7)) {
            if item.isCompleted {
                item.markIncomplete()
            } else {
                item.markComplete()
            }
        }
        refreshCompletedSummary()

        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }

    private func deleteItem(_ item: ListItem) {
        withAnimation(reduceMotion ? .easeOut(duration: 0.14) : .easeOut(duration: 0.25)) {
            if item.agentTaskId == nil {
                modelContext.delete(item)
            } else {
                item.markDeleted()
            }
        }
        refreshCompletedSummary()

        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.warning)
    }

    private func clearCompleted() {
        let itemsToClear = fetchCompletedItemsForClear()
        withAnimation(stackAnimation) {
            for item in itemsToClear {
                if item.agentTaskId == nil {
                    modelContext.delete(item)
                } else {
                    item.markDeleted()
                }
            }
            showCompletedItems = false
        }
        refreshCompletedSummary()
    }

    private func fetchCompletedItemsForClear() -> [ListItem] {
        let descriptor = FetchDescriptor<ListItem>(
            predicate: #Predicate { $0.isCompleted && $0.deletedAt == nil },
            sortBy: [SortDescriptor(\.completedAt, order: .reverse)]
        )
        return (try? modelContext.fetch(descriptor)) ?? completedItems
    }

    private func refreshCompletedSummary() {
        let descriptor = FetchDescriptor<ListItem>(
            predicate: #Predicate { $0.isCompleted && $0.deletedAt == nil }
        )
        completedItemCount = (try? modelContext.fetchCount(descriptor)) ?? completedItems.count
    }

    private func seedSelectedCategory() {
        guard !didSeedSelectedCategory else { return }
        didSeedSelectedCategory = true

        if let firstActiveCategory = ListCategory.allCases.first(where: { category in
            !(groupedActiveItems[category] ?? []).isEmpty
        }) {
            selectedCategory = firstActiveCategory
            expandedCategory = firstActiveCategory
        } else {
            selectedCategory = .todo
            expandedCategory = .todo
        }
    }

    private func startStackReveal() {
        guard !didRevealStacks else { return }

        if reduceMotion {
            didRevealStacks = true
        } else {
            withAnimation(.spring(response: 0.58, dampingFraction: 0.78)) {
                didRevealStacks = true
            }
        }
    }

    private func startAmbientMotion() {
        guard !reduceMotion, !ambientPhase else { return }

        withAnimation(.easeInOut(duration: 5.8).repeatForever(autoreverses: true)) {
            ambientPhase = true
        }
    }

    private func launchThrowPreview(title: String, category: ListCategory) {
        guard !reduceMotion else { return }

        throwPreview = ThrowPreview(title: title, category: category)
        throwPreviewIsFlying = false

        DispatchQueue.main.async {
            withAnimation(.interpolatingSpring(stiffness: 210, damping: 24).speed(0.92)) {
                throwPreviewIsFlying = true
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.62) {
            throwPreview = nil
            throwPreviewIsFlying = false
        }
    }

    private func selectCategory(_ category: ListCategory) {
        withAnimation(stackAnimation) {
            selectedCategory = category
            expandedCategory = expandedCategory == category ? nil : category
        }

        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }

    private func handleCategoryDrag(_ category: ListCategory, value: DragGesture.Value) {
        let projectedY = value.predictedEndTranslation.height

        withAnimation(stackAnimation) {
            if expandedCategory == category && projectedY > 80 {
                expandedCategory = nil
            } else if expandedCategory == nil && projectedY < -44 {
                selectedCategory = category
                expandedCategory = category
            }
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
}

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

// MARK: - Add Item Bar
struct AddItemBar: View {
    @Binding var inputText: String
    let selectedCategory: ListCategory
    var isInputFocused: FocusState<Bool>.Binding
    let onToggleCategoryPicker: () -> Void
    let onSubmit: () -> Void

    private var hasInput: Bool {
        !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var foreground: Color {
        selectedCategory.walletForegroundColor
    }

    private var secondaryForeground: Color {
        foreground.opacity(selectedCategory.walletUsesLightText ? 0.70 : 0.58)
    }

    var body: some View {
        VStack(spacing: 0) {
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
                    .padding(.top, BrutalistTheme.Spacing.xs)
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

    private var categoryButton: some View {
        Button(action: onToggleCategoryPicker) {
            VStack(spacing: 5) {
                Image(systemName: selectedCategory.icon)
                    .font(.system(size: 17, weight: .black))
                    .foregroundColor(foreground)
                    .frame(width: 34, height: 34)
                    .background(foreground.opacity(selectedCategory.walletUsesLightText ? 0.16 : 0.11))
                    .clipShape(Circle())

                HStack(spacing: 3) {
                    Text("STACK")
                        .font(.system(size: 8, weight: .black, design: .monospaced))
                        .tracking(0.8)

                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 7, weight: .black))
                }
                .foregroundColor(secondaryForeground)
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
            Text("ADD TO \(selectedCategory.rawValue.uppercased())")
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
            .accessibilityHint("Adds item to \(selectedCategory.rawValue)")
        }
        .padding(.horizontal, BrutalistTheme.Spacing.md)
        .frame(minHeight: 62)
        .background(BrutalistTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(
                    isInputFocused.wrappedValue ? BrutalistTheme.ink.opacity(0.32) : BrutalistTheme.ink.opacity(0.08),
                    lineWidth: isInputFocused.wrappedValue ? 1.5 : 1)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 5)
    }

    private var submitButton: some View {
        Button(action: onSubmit) {
            Image(systemName: "arrow.up")
                .font(.system(size: 17, weight: .black))
                .foregroundColor(hasInput ? foreground : BrutalistTheme.inkTertiary)
                .frame(width: 54, height: 62)
                .background {
                    if hasInput {
                        realisticCardBackground(for: selectedCategory)
                    } else {
                        BrutalistTheme.ink.opacity(0.06)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    if hasInput {
                        walletCardChrome(for: selectedCategory, cornerRadius: 18)
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.black.opacity(hasInput ? 0.10 : 0.06), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(!hasInput)
        .shadow(color: Color.black.opacity(hasInput ? 0.12 : 0.04), radius: hasInput ? 10 : 4, x: 0, y: hasInput ? 5 : 2)
        .animation(.easeOut(duration: 0.18), value: hasInput)
        .accessibilityLabel("Add item")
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

extension ListCategory {
    var walletUsesLightText: Bool {
        switch self {
        case .shopping, .todo, .reminder, .household:
            return true
        case .note, .grocery:
            return false
        }
    }

    var walletForegroundColor: Color {
        walletUsesLightText ? .white : BrutalistTheme.ink
    }

    var cardImageName: String {
        switch self {
        case .grocery: return "GroceryCard"
        case .shopping: return "ShoppingCard"
        case .household: return "HouseholdCard"
        case .reminder: return "ReminderCard"
        case .todo: return "TodoCard"
        case .note: return "NoteCard"
        }
    }
}

// MARK: - Parsed Item Helper
struct ParsedItem {
    var title: String
    var notes: String = ""
    var category: ListCategory?
    var priority: ListPriority = .medium
    var expirationType: ExpirationType = .none
    var expirationDate: Date?
}

struct ThrowPreview: Identifiable {
    let id = UUID()
    let title: String
    let category: ListCategory
}

@ViewBuilder
private func realisticCardBackground(for category: ListCategory) -> some View {
    let chromeWashEnabled = WalletCardPrototypeFlags.chromeWashEnabled

    ZStack {
        Image(category.cardImageName)
            .resizable()
            .scaledToFill()
            .saturation(category.walletUsesLightText ? 1.38 : 1.48)
            .contrast(1.28)
            .brightness(category.walletUsesLightText ? 0.0 : 0.035)

        category.brutalistColor
            .opacity(category.walletUsesLightText ? 0.50 : 0.18)
            .blendMode(category.walletUsesLightText ? .multiply : .overlay)

        LinearGradient(
            colors: [
                Color.black.opacity(category.walletUsesLightText ? 0.38 : 0.0),
                Color.black.opacity(category.walletUsesLightText ? 0.10 : 0.0),
                Color.white.opacity(chromeWashEnabled && !category.walletUsesLightText ? 0.10 : 0.0)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )

        if chromeWashEnabled {
            LinearGradient(
                colors: [
                    Color.white.opacity(category.walletUsesLightText ? 0.14 : 0.08),
                    Color.white.opacity(0.0),
                    Color.clear
                ],
                startPoint: .topLeading,
                endPoint: .center
            )
            .blendMode(.screen)
        }
    }
}

@ViewBuilder
private func walletCardChrome(for category: ListCategory, cornerRadius: CGFloat) -> some View {
    let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

    if WalletCardPrototypeFlags.chromeWashEnabled {
        ZStack {
            LinearGradient(
                colors: [
                    Color.white.opacity(category.walletUsesLightText ? 0.24 : 0.28),
                    Color.white.opacity(0.025),
                    Color.black.opacity(category.walletUsesLightText ? 0.18 : 0.10)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .blendMode(.softLight)

            LinearGradient(
                colors: [
                    Color.white.opacity(0.18),
                    Color.clear,
                    Color.white.opacity(0.06)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .mask(
                Rectangle()
                    .rotationEffect(.degrees(-18))
                    .offset(x: -70)
            )
            .blendMode(.screen)

            shape
                .strokeBorder(Color.white.opacity(category.walletUsesLightText ? 0.18 : 0.24), lineWidth: 1)
                .blendMode(.screen)

            shape
                .strokeBorder(Color.black.opacity(0.18), lineWidth: 0.6)
                .offset(y: 0.5)
        }
        .clipShape(shape)
        .allowsHitTesting(false)
    }
}

struct ListItemInputParser {
    var calendar: Calendar = .current
    var now: () -> Date = Date.init

    func parse(_ text: String) -> ParsedItem {
        var result = ParsedItem(title: text)
        let lowercased = text.lowercased()

        if lowercased.contains("buy") || lowercased.contains("need") || lowercased.contains("get") {
            if lowercased.contains("grocery") || lowercased.contains("food")
                || lowercased.contains("milk") || lowercased.contains("bread")
                || lowercased.contains("eggs") || lowercased.contains("fruit")
            {
                result.category = .grocery
            } else {
                result.category = .shopping
            }
        }

        if lowercased.contains("house") || lowercased.contains("home")
            || lowercased.contains("clean") || lowercased.contains("fix")
            || lowercased.contains("batteries") || lowercased.contains("decoration")
        {
            result.category = .household
        }

        if lowercased.contains("remember") || lowercased.contains("don't forget")
            || lowercased.contains("remind")
        {
            result.category = .reminder
        }

        if lowercased.contains("note:") || lowercased.contains("idea:") {
            result.category = .note
        }

        if lowercased.contains("urgent") || lowercased.contains("asap")
            || lowercased.contains("important")
        {
            result.priority = .high
        }

        let referenceDate = now()
        if lowercased.contains("today") {
            result.expirationType = .today
            result.expirationDate = calendar.date(bySettingHour: 23, minute: 59, second: 59, of: referenceDate)
                ?? referenceDate
        } else if lowercased.contains("this week") || lowercased.contains("soon") {
            result.expirationType = .thisWeek
            result.expirationDate = calendar.date(byAdding: .day, value: 7, to: referenceDate)
                ?? referenceDate
        }

        return result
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

#Preview {
    ContentView()
        .modelContainer(for: ListItem.self, inMemory: true)
        .environmentObject(AgentSettings())
}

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
