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

@ViewBuilder
func realisticCardBackground(for category: ListCategory) -> some View {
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
func walletCardChrome(for category: ListCategory, cornerRadius: CGFloat) -> some View {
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
