//
//  ContentView.swift
//  The List
//
//  Created by Quincy Obeng on 12/4/25.
//

import Combine
import SwiftData
import SwiftUI

// MARK: - Keyboard Observer
final class KeyboardObserver: ObservableObject {
    @Published var keyboardHeight: CGFloat = 0
    private var cancellables = Set<AnyCancellable>()

    init() {
        NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)
            .compactMap { notification in
                (notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect)?.height
            }
            .receive(on: DispatchQueue.main)  // Ensure main thread for SwiftUI state updates
            .sink { [weak self] height in
                withAnimation(.easeOut(duration: 0.25)) {
                    self?.keyboardHeight = height
                }
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)
            .receive(on: DispatchQueue.main)  // Ensure main thread for SwiftUI state updates
            .sink { [weak self] _ in
                withAnimation(.easeOut(duration: 0.25)) {
                    self?.keyboardHeight = 0
                }
            }
            .store(in: &cancellables)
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
    @Query(sort: \ListItem.createdAt, order: .reverse) private var items: [ListItem]
    @StateObject private var keyboardObserver = KeyboardObserver()

    @State private var inputText: String = ""
    @State private var selectedCategory: ListCategory = .todo
    @State private var showCompletedItems = false
    @State private var showingCategoryPicker = false
    @State private var showingAgentSettings = false
    @State private var detailItem: ListItem?
    @FocusState private var isInputFocused: Bool

    var activeItems: [ListItem] {
        items.filter { !$0.isCompleted }
    }

    var completedItems: [ListItem] {
        items.filter { $0.isCompleted }
    }

    var groupedActiveItems: [ListCategory: [ListItem]] {
        Dictionary(grouping: activeItems, by: { $0.category })
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Background
                BrutalistTheme.background
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    // Header
                    headerView(safeAreaTop: geometry.safeAreaInsets.top)

                    // Main content
                    if items.isEmpty {
                        emptyStateView
                            .contentShape(Rectangle())
                            .onTapGesture {
                                isInputFocused = false
                            }
                    } else {
                        listView
                            .simultaneousGesture(
                                TapGesture().onEnded { _ in
                                    // Only dismiss keyboard, don't block other gestures
                                }
                            )
                            .onTapGesture {
                                isInputFocused = false
                            }
                    }

                    Spacer(minLength: 0)

                    // Input bar with keyboard-aware padding
                    inputBarView
                        .background(BrutalistTheme.background)
                }
                // Keyboard-aware padding - properly positions input above keyboard on physical devices
                .padding(
                    .bottom,
                    keyboardObserver.keyboardHeight > 0
                        ? max(0, keyboardObserver.keyboardHeight - geometry.safeAreaInsets.bottom) : 0)
                .animation(.easeOut(duration: 0.25), value: keyboardObserver.keyboardHeight)

                // Category picker overlay - at root level so it covers everything
                if showingCategoryPicker {
                    categoryPickerOverlay
                        .transition(.opacity)
                }
            }
            // REMOVED: .ignoresSafeArea(.keyboard, edges: .bottom) - was conflicting with manual keyboard padding
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: showingCategoryPicker)
        .animation(.easeOut(duration: 0.25), value: keyboardObserver.keyboardHeight)
        .sheet(isPresented: $showingAgentSettings) {
            AgentSettingsView()
        }
        .sheet(item: $detailItem) { item in
            AgentItemDetailView(item: item)
        }
    }

    // MARK: - Brutalist Header
    private func headerView(safeAreaTop: CGFloat) -> some View {
        VStack(spacing: 0) {
            // Top bar with title
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: BrutalistTheme.Spacing.xs) {
                    Text("THE")
                        .font(.system(size: 14, weight: .medium, design: .monospaced))
                        .tracking(4)
                        .foregroundColor(BrutalistTheme.inkTertiary)

                    Text("LIST")
                        .font(.system(size: 48, weight: .black, design: .default))
                        .tracking(-2)
                        .foregroundColor(BrutalistTheme.ink)
                }

                Spacer()

                // Stats pill
                VStack(alignment: .trailing, spacing: BrutalistTheme.Spacing.xs) {
                    HStack(spacing: BrutalistTheme.Spacing.sm) {
                        Circle()
                            .fill(BrutalistTheme.accentGradient)
                            .frame(width: 8, height: 8)

                        Text("\(activeItems.count)")
                            .font(.system(size: 28, weight: .bold, design: .monospaced))
                            .foregroundColor(BrutalistTheme.ink)
                    }

                    Text("ACTIVE")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .tracking(2)
                        .foregroundColor(BrutalistTheme.inkTertiary)
                }

                Button {
                    showingAgentSettings = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(BrutalistTheme.ink)
                        .frame(width: 36, height: 36)
                        .background(BrutalistTheme.surface)
                        .overlay(Rectangle().stroke(BrutalistTheme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Agent settings")
                .padding(.leading, BrutalistTheme.Spacing.sm)
            }
            .padding(.horizontal, BrutalistTheme.Spacing.lg)
            .padding(.top, safeAreaTop + BrutalistTheme.Spacing.xs)
            .padding(.bottom, BrutalistTheme.Spacing.sm)

            // Action bar
            HStack(spacing: BrutalistTheme.Spacing.sm) {
                // Filter toggle
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        showCompletedItems.toggle()
                    }
                } label: {
                    HStack(spacing: BrutalistTheme.Spacing.sm) {
                        Rectangle()
                            .fill(
                                showCompletedItems
                                    ? BrutalistTheme.accentPrimary : BrutalistTheme.inkTertiary
                            )
                            .frame(width: 3, height: 16)

                        Text(showCompletedItems ? "HIDE DONE" : "SHOW DONE")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .tracking(1)
                            .foregroundColor(
                                showCompletedItems
                                    ? BrutalistTheme.accentPrimary : BrutalistTheme.inkSecondary)
                    }
                    .padding(.horizontal, BrutalistTheme.Spacing.md)
                    .padding(.vertical, BrutalistTheme.Spacing.sm)
                    .background(BrutalistTheme.surface)
                    .brutalistCard(elevation: .low)
                }
                .buttonStyle(.plain)

                Spacer()

                // Completed count
                if !completedItems.isEmpty {
                    HStack(spacing: BrutalistTheme.Spacing.xs) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                        Text("\(completedItems.count)")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(BrutalistTheme.success)
                    .padding(.horizontal, BrutalistTheme.Spacing.md)
                    .padding(.vertical, BrutalistTheme.Spacing.sm)
                    .background(BrutalistTheme.success.opacity(0.1))
                }
            }
            .padding(.horizontal, BrutalistTheme.Spacing.lg)
            .padding(.bottom, BrutalistTheme.Spacing.md)

            // Divider line
            Rectangle()
                .fill(BrutalistTheme.ink)
                .frame(height: 2)
        }
        .background(BrutalistTheme.background)
    }

    // MARK: - Empty State
    private var emptyStateView: some View {
        VStack(spacing: BrutalistTheme.Spacing.xl) {
            Spacer()

            // Geometric shape decoration
            ZStack {
                Rectangle()
                    .fill(BrutalistTheme.accentGradient.opacity(0.1))
                    .frame(width: 140, height: 140)
                    .rotationEffect(.degrees(12))

                Rectangle()
                    .stroke(BrutalistTheme.ink, lineWidth: 3)
                    .frame(width: 100, height: 100)

                Image(systemName: "plus")
                    .font(.system(size: 32, weight: .light))
                    .foregroundColor(BrutalistTheme.ink)
            }

            VStack(spacing: BrutalistTheme.Spacing.md) {
                Text("NOTHING HERE")
                    .font(.system(size: 24, weight: .black, design: .default))
                    .tracking(2)
                    .foregroundColor(BrutalistTheme.ink)

                Text("Add your first item below.\nKeep it simple.")
                    .font(.system(size: 15, weight: .regular, design: .default))
                    .foregroundColor(BrutalistTheme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }

            Spacer()
            Spacer()
        }
        .padding(BrutalistTheme.Spacing.lg)
    }

    // MARK: - List View
    private var listView: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 0) {
                // Active items grouped by category
                ForEach(ListCategory.allCases, id: \.self) { category in
                    if let categoryItems = groupedActiveItems[category], !categoryItems.isEmpty {
                        categorySection(category: category, items: categoryItems)
                    }
                }

                // Completed items section
                if showCompletedItems && !completedItems.isEmpty {
                    completedSection
                }

                // Bottom padding
                Color.clear.frame(height: 120)
            }
        }
    }

    // MARK: - Category Section
    private func categorySection(category: ListCategory, items: [ListItem]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Section header
            HStack(spacing: BrutalistTheme.Spacing.sm) {
                Rectangle()
                    .fill(category.brutalistColor)
                    .frame(width: 4, height: 20)

                Text(category.rawValue.uppercased())
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .tracking(2)
                    .foregroundColor(BrutalistTheme.ink)

                Text("—")
                    .foregroundColor(BrutalistTheme.inkTertiary)

                Text("\(items.count)")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(BrutalistTheme.inkTertiary)

                Spacer()
            }
            .padding(.horizontal, BrutalistTheme.Spacing.lg)
            .padding(.top, BrutalistTheme.Spacing.lg)
            .padding(.bottom, BrutalistTheme.Spacing.md)

            // Items
            ForEach(items) { item in
                BrutalistListItemRow(item: item) {
                    toggleComplete(item)
                } onDelete: {
                    deleteItem(item)
                } onTap: {
                    detailItem = item
                }
            }
        }
    }

    // MARK: - Completed Section
    private var completedSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Section header
            HStack(spacing: BrutalistTheme.Spacing.sm) {
                Rectangle()
                    .fill(BrutalistTheme.success)
                    .frame(width: 4, height: 20)

                Text("COMPLETED")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .tracking(2)
                    .foregroundColor(BrutalistTheme.inkSecondary)

                Spacer()

                Button {
                    clearCompleted()
                } label: {
                    Text("CLEAR")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1)
                        .foregroundColor(BrutalistTheme.danger)
                        .padding(.horizontal, BrutalistTheme.Spacing.md)
                        .padding(.vertical, BrutalistTheme.Spacing.xs)
                        .overlay(
                            Rectangle()
                                .stroke(BrutalistTheme.danger.opacity(0.5), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, BrutalistTheme.Spacing.lg)
            .padding(.top, BrutalistTheme.Spacing.xl)
            .padding(.bottom, BrutalistTheme.Spacing.md)

            ForEach(completedItems) { item in
                BrutalistListItemRow(item: item) {
                    toggleComplete(item)
                } onDelete: {
                    deleteItem(item)
                } onTap: {
                    detailItem = item
                }
            }
        }
    }

    // MARK: - Input Bar
    private var inputBarView: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(BrutalistTheme.ink)
                .frame(height: 2)

            // Single integrated input row
            HStack(alignment: .bottom, spacing: BrutalistTheme.Spacing.sm) {
                // Category indicator - compact pill
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        showingCategoryPicker.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(selectedCategory.brutalistColor)
                            .frame(width: 8, height: 8)
                        
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(BrutalistTheme.inkSecondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 10)
                    .background(BrutalistTheme.surface)
                    .overlay(
                        Rectangle()
                            .stroke(BrutalistTheme.border, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)

                // Text input - clean and minimal
                VStack(alignment: .trailing, spacing: 4) {
                    TextField(
                        "", text: $inputText,
                        prompt: Text("Add to \(selectedCategory.rawValue.lowercased())...")
                            .foregroundColor(BrutalistTheme.inkTertiary),
                        axis: .vertical
                    )
                    .font(.system(size: 16, weight: .regular, design: .default))
                    .foregroundColor(BrutalistTheme.ink)
                    .lineLimit(1...6)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, BrutalistTheme.Spacing.md)
                    .padding(.vertical, BrutalistTheme.Spacing.sm + 2)
                    .background(BrutalistTheme.surface)
                    .overlay(
                        Rectangle()
                            .stroke(
                                isInputFocused ? BrutalistTheme.ink : BrutalistTheme.border,
                                lineWidth: isInputFocused ? 2 : 1)
                    )
                    .focused($isInputFocused)
                    .submitLabel(.send)
                    .onSubmit {
                        addItemFromInput()
                    }
                    .onChange(of: inputText) { oldValue, newValue in
                        if newValue.count > 500 {
                            inputText = String(newValue.prefix(500))
                        }
                    }
                    
                    // Inline character count - only when actively typing with content
                    if isInputFocused && inputText.count > 50 {
                        Text("\(inputText.count)/500")
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundColor(
                                inputText.count > 450 ? BrutalistTheme.warning : BrutalistTheme.inkTertiary
                            )
                            .padding(.trailing, 4)
                            .transition(.opacity.combined(with: .scale(scale: 0.8)))
                    }
                }

                // Submit button
                Button {
                    addItemFromInput()
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(
                            inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty 
                                ? BrutalistTheme.inkTertiary 
                                : .white
                        )
                        .frame(width: 40, height: 40)
                        .background(
                            inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty 
                                ? BrutalistTheme.surface 
                                : BrutalistTheme.ink
                        )
                        .overlay(
                            Rectangle()
                                .stroke(
                                    inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty 
                                        ? BrutalistTheme.border 
                                        : .clear,
                                    lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .animation(.easeOut(duration: 0.15), value: inputText.isEmpty)
            }
            .padding(.horizontal, BrutalistTheme.Spacing.md)
            .padding(.vertical, BrutalistTheme.Spacing.sm + 4)
            .background(BrutalistTheme.background)
        }
    }

    // MARK: - Category Picker
    private var categoryPickerOverlay: some View {
        ZStack {
            // Dimmed background - tappable to dismiss
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture {
                    showingCategoryPicker = false
                }

            // Picker panel
            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: 0) {
                    // Header
                    HStack {
                        Text("SELECT CATEGORY")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .tracking(2)
                            .foregroundColor(BrutalistTheme.inkSecondary)

                        Spacer()

                        Button {
                            showingCategoryPicker = false
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(BrutalistTheme.inkTertiary)
                                .frame(width: 32, height: 32)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, BrutalistTheme.Spacing.lg)
                    .padding(.vertical, BrutalistTheme.Spacing.md)
                    .background(BrutalistTheme.background)

                    Rectangle()
                        .fill(BrutalistTheme.border)
                        .frame(height: 1)

                    // Category options
                    ForEach(ListCategory.allCases, id: \.self) { category in
                        Button {
                            selectedCategory = category
                            showingCategoryPicker = false
                        } label: {
                            HStack(spacing: BrutalistTheme.Spacing.md) {
                                Rectangle()
                                    .fill(category.brutalistColor)
                                    .frame(width: 4, height: 28)

                                Image(systemName: category.icon)
                                    .font(.system(size: 18, weight: .medium))
                                    .foregroundColor(BrutalistTheme.ink)
                                    .frame(width: 28)

                                Text(category.rawValue.uppercased())
                                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                                    .tracking(1)
                                    .foregroundColor(BrutalistTheme.ink)

                                Spacer()

                                if category == selectedCategory {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(BrutalistTheme.accentPrimary)
                                }
                            }
                            .padding(.horizontal, BrutalistTheme.Spacing.lg)
                            .padding(.vertical, BrutalistTheme.Spacing.md + 4)
                            .background(
                                category == selectedCategory
                                    ? BrutalistTheme.accentPrimary.opacity(0.08)
                                    : BrutalistTheme.surface)
                        }
                        .buttonStyle(.plain)

                        if category != ListCategory.allCases.last {
                            Rectangle()
                                .fill(BrutalistTheme.border)
                                .frame(height: 1)
                                .padding(
                                    .leading,
                                    BrutalistTheme.Spacing.lg + 4 + BrutalistTheme.Spacing.md + 28)
                        }
                    }
                }
                .background(BrutalistTheme.surface)
                .overlay(
                    Rectangle()
                        .stroke(BrutalistTheme.ink, lineWidth: 2)
                )
                .padding(.horizontal, BrutalistTheme.Spacing.lg)
                .padding(.bottom, BrutalistTheme.Spacing.xl)
            }
        }
    }

    // MARK: - Helper Functions
    private func addItemFromInput() {
        guard !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        let parsedItem = parseInput(inputText)

        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
            let newItem = ListItem(
                title: parsedItem.title,
                notes: parsedItem.notes,
                category: parsedItem.category ?? selectedCategory,
                priority: parsedItem.priority,
                expirationType: parsedItem.expirationType,
                expirationDate: parsedItem.expirationDate
            )
            modelContext.insert(newItem)
            inputText = ""
        }

        // Dismiss keyboard after adding item
        isInputFocused = false

        let generator = UIImpactFeedbackGenerator(style: .rigid)
        generator.impactOccurred()
    }

    private func parseInput(_ text: String) -> ParsedItem {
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

        if lowercased.contains("today") {
            result.expirationType = .today
            // Safely handle optional date - fallback to end of current day
            if let todayEnd = Calendar.current.date(bySettingHour: 23, minute: 59, second: 59, of: Date()) {
                result.expirationDate = todayEnd
            } else {
                result.expirationDate = Date()
            }
        } else if lowercased.contains("this week") || lowercased.contains("soon") {
            result.expirationType = .thisWeek
            // Safely handle optional date - fallback to 7 days from now
            if let weekFromNow = Calendar.current.date(byAdding: .day, value: 7, to: Date()) {
                result.expirationDate = weekFromNow
            } else {
                result.expirationDate = Date()
            }
        }

        return result
    }

    private func toggleComplete(_ item: ListItem) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
            if item.isCompleted {
                item.markIncomplete()
            } else {
                item.markComplete()
            }
        }

        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }

    private func deleteItem(_ item: ListItem) {
        withAnimation(.easeOut(duration: 0.25)) {
            modelContext.delete(item)
        }

        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.warning)
    }

    private func clearCompleted() {
        withAnimation {
            for item in completedItems {
                modelContext.delete(item)
            }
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
            .accessibilityLabel(item.isCompleted ? "Mark as incomplete" : "Mark as complete")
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
            .accessibilityLabel("Delete item")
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
        NavigationStack {
            Form {
                Section("Item") {
                    LabeledContent("Title", value: item.title)
                    if !item.notes.isEmpty {
                        LabeledContent("Notes", value: item.notes)
                    }
                    LabeledContent("Category", value: item.category.rawValue)
                    LabeledContent("Priority", value: item.priority.label)
                }

                Section("Agent") {
                    HStack {
                        Image(systemName: item.agentStatus.icon)
                        Text(item.agentStatus.label)
                    }
                    if let id = item.agentTaskId {
                        LabeledContent("Task ID", value: id)
                            .font(.footnote.monospaced())
                    }
                    if let submitted = item.agentSubmittedAt {
                        LabeledContent("Submitted", value: submitted.formatted(date: .abbreviated, time: .shortened))
                    }
                    if let updated = item.agentUpdatedAt {
                        LabeledContent("Updated", value: updated.formatted(date: .abbreviated, time: .shortened))
                    }
                }

                if let result = item.agentResult, !result.isEmpty {
                    Section("Result") {
                        Text(result)
                            .font(.body.monospaced())
                            .textSelection(.enabled)
                    }
                }

                if let err = item.agentError, !err.isEmpty {
                    Section("Error") {
                        Text(err)
                            .font(.body.monospaced())
                            .foregroundColor(.red)
                            .textSelection(.enabled)
                    }
                }
            }
            .navigationTitle("Details")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
