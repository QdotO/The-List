//
//  ContentView.swift
//  The List
//
//  Created by Quincy Obeng on 12/4/25.
//

import SwiftData
import SwiftUI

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
    @State private var categorySuggestionDecision: CategorySuggestionDecision?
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

    private var trimmedInputText: String {
        inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var parsedDraft: ParsedItem? {
        guard !trimmedInputText.isEmpty else { return nil }
        return inputParser.parse(inputText)
    }

    private var suggestedCategory: ListCategory? {
        guard let parsedCategory = parsedDraft?.category, parsedCategory != selectedCategory else {
            return nil
        }
        return parsedCategory
    }

    private var needsCategoryConfirmation: Bool {
        guard let suggestedCategory else { return false }

        switch categorySuggestionDecision {
        case .useSuggestion(suggestedCategory), .keepCurrent(suggestedCategory):
            return false
        default:
            return true
        }
    }

    private var resolvedInputCategory: ListCategory {
        guard let suggestedCategory else { return selectedCategory }

        if case .useSuggestion(suggestedCategory) = categorySuggestionDecision {
            return suggestedCategory
        }

        return selectedCategory
    }

    private var canSubmitInput: Bool {
        !trimmedInputText.isEmpty && !needsCategoryConfirmation
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                BrutalistTheme.background
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    LedgerHeaderView(activeCount: activeItems.count, safeAreaTop: geometry.safeAreaInsets.top) { showingAgentSettings = true }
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
                    CategoryPickerOverlay(
                        groupedActiveItems: groupedActiveItems,
                        selectedCategory: selectedCategory,
                        stackAnimation: stackAnimation,
                        onSelectCategory: selectCategoryFromPicker,
                        onDismiss: { showingCategoryPicker = false }
                    )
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
        .onChange(of: inputText) { _, _ in
            categorySuggestionDecision = nil
        }
        .onChange(of: selectedCategory) { _, _ in
            categorySuggestionDecision = nil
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

            CaptureDock(
                inputText: $inputText,
                selectedCategory: selectedCategory,
                resolvedCategory: resolvedInputCategory,
                suggestedCategory: suggestedCategory,
                canSubmit: canSubmitInput,
                needsCategoryConfirmation: needsCategoryConfirmation,
                isInputFocused: $isInputFocused,
                onToggleCategoryPicker: toggleCategoryPicker,
                onUseSuggestion: useSuggestedCategory,
                onKeepCurrent: keepSelectedCategory,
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

    // MARK: - Helper Functions
    private func toggleCategoryPicker() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            if !showingCategoryPicker {
                showCompletedItems = false
                detailItem = nil
            }
            showingCategoryPicker.toggle()
        }
    }

    private func addItemFromInput() {
        guard canSubmitInput else { return }

        let parsedItem = inputParser.parse(inputText)
        let destinationCategory = resolvedInputCategory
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
            categorySuggestionDecision = nil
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
            showCompletedItems = false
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
                showCompletedItems = false
                expandedCategory = category
            }
        }
    }

    private func useSuggestedCategory(_ category: ListCategory) {
        withAnimation(stackAnimation) {
            categorySuggestionDecision = .useSuggestion(category)
        }
    }

    private func keepSelectedCategory(for suggestedCategory: ListCategory) {
        withAnimation(stackAnimation) {
            categorySuggestionDecision = .keepCurrent(suggestedCategory)
        }
    }

    private func selectCategoryFromPicker(_ category: ListCategory) {
        selectedCategory = category
        expandedCategory = category
        showingCategoryPicker = false
        showCompletedItems = false
        if !inputText.isEmpty {
            isInputFocused = true
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: ListItem.self, inMemory: true)
        .environmentObject(AgentSettings())
}
