import SwiftUI

// MARK: - Theme

struct Theme {
    // MARK: - Colors
    
    struct Colors {
        // Primary palette - warm, encouraging (works in both modes)
        static let primary = Color(hex: "FF6B6B") // Coral
        static let primaryLight = Color(hex: "FFE5E5")
        static let secondary = Color(hex: "4ECDC4") // Teal
        static let secondaryLight = Color(hex: "E5FFFE")
        static let accent = Color(hex: "FFE66D") // Sunny yellow
        
        // Semantic colors
        static let success = Color(hex: "95E1A3") // Soft green
        static let warning = Color(hex: "FFB347") // Warm orange
        static let danger = Color(hex: "FF6B6B") // Same as primary
        
        // Backgrounds - adaptive for dark mode
        static let background = Color(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(hex: "1C1C1E") ?? .systemBackground
                : UIColor(hex: "FAFBFC") ?? .systemBackground
        })
        static let surface = Color(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(hex: "2C2C2E") ?? .secondarySystemBackground
                : UIColor.white
        })
        static let surfaceSecondary = Color(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(hex: "3A3A3C") ?? .tertiarySystemBackground
                : UIColor(hex: "F7F8FA") ?? .secondarySystemBackground
        })
        static let card = Color(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(hex: "2C2C2E") ?? .secondarySystemBackground
                : UIColor.white
        })
        
        // Text - adaptive for dark mode
        static let textPrimary = Color(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(hex: "F5F5F7") ?? .label
                : UIColor(hex: "2D3436") ?? .label
        })
        static let textSecondary = Color(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(hex: "A1A1A6") ?? .secondaryLabel
                : UIColor(hex: "636E72") ?? .secondaryLabel
        })
        static let textTertiary = Color(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(hex: "636366") ?? .tertiaryLabel
                : UIColor(hex: "B2BEC3") ?? .tertiaryLabel
        })
        static let textOnPrimary = Color.white
        
        // Contribution graph states
        static let contributionCompleted = primary
        static let contributionMissed = Color(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(hex: "3A3A3C") ?? .separator
                : UIColor(hex: "DFE6E9") ?? .separator
        })
        static let contributionNotApplicable = Color(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(hex: "2C2C2E") ?? .tertiarySystemBackground
                : UIColor(hex: "F7F8FA") ?? .tertiarySystemBackground
        })
        
        // Streak badge colors
        static let streakBronze = Color(hex: "CD7F32")
        static let streakSilver = Color(hex: "C0C0C0")
        static let streakGold = Color(hex: "FFD700")
        static let streakPlatinum = Color(hex: "E5E4E2")
    }
    
    // MARK: - Typography
    
    struct Typography {
        static let largeTitle = Font.system(size: 34, weight: .bold, design: .rounded)
        static let title = Font.system(size: 28, weight: .bold, design: .rounded)
        static let title2 = Font.system(size: 22, weight: .semibold, design: .rounded)
        static let title3 = Font.system(size: 20, weight: .semibold, design: .rounded)
        static let headline = Font.system(size: 17, weight: .semibold, design: .rounded)
        static let body = Font.system(size: 17, weight: .regular, design: .rounded)
        static let callout = Font.system(size: 16, weight: .regular, design: .rounded)
        static let subheadline = Font.system(size: 15, weight: .regular, design: .rounded)
        static let footnote = Font.system(size: 13, weight: .regular, design: .rounded)
        static let caption = Font.system(size: 12, weight: .regular, design: .rounded)
        static let caption2 = Font.system(size: 11, weight: .regular, design: .rounded)
        
        // Display numbers - for streaks and stats
        static let displayLarge = Font.system(size: 48, weight: .bold, design: .rounded)
        static let displayMedium = Font.system(size: 36, weight: .bold, design: .rounded)
        static let displaySmall = Font.system(size: 24, weight: .bold, design: .rounded)
    }
    
    // MARK: - Spacing
    
    struct Spacing {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 20
        static let xxl: CGFloat = 24
        static let xxxl: CGFloat = 32
    }
    
    // MARK: - Radii
    
    struct Radii {
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 20
        static let xxl: CGFloat = 24
        static let full: CGFloat = 1000
    }
    
    // MARK: - Shadows
    
    struct Shadows {
        static let sm = Color.black.opacity(0.05)
        static let md = Color.black.opacity(0.08)
        static let lg = Color.black.opacity(0.12)
        
        static func drop(_ level: ShadowLevel) -> some View {
            EmptyView()
        }
    }
    
    // MARK: - Animation Durations
    
    struct Animation {
        static let fast: Double = 0.15
        static let normal: Double = 0.25
        static let slow: Double = 0.4
        static let celebration: Double = 0.6
        
        // Spring configs
        static let springBouncy = SwiftUI.Animation.spring(response: 0.4, dampingFraction: 0.6, blendDuration: 0)
        static let springSnappy = SwiftUI.Animation.spring(response: 0.3, dampingFraction: 0.8, blendDuration: 0)
        static let springGentle = SwiftUI.Animation.spring(response: 0.5, dampingFraction: 0.7, blendDuration: 0)
    }
    
    // MARK: - Haptics
    
    struct Haptics {
        static func light() {
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
        }
        
        static func medium() {
            let generator = UIImpactFeedbackGenerator(style: .medium)
            generator.impactOccurred()
        }
        
        static func success() {
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
        }
        
        static func celebration() {
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
        }
    }
}

enum ShadowLevel {
    case sm, md, lg
}

// MARK: - UIColor Extension

extension UIColor {
    convenience init?(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            return nil
        }
        
        self.init(
            red: CGFloat(r) / 255,
            green: CGFloat(g) / 255,
            blue: CGFloat(b) / 255,
            alpha: CGFloat(a) / 255
        )
    }
}

// MARK: - Color Extension

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - View Modifiers

struct CardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Theme.Colors.card)
            .cornerRadius(Theme.Radii.lg)
            .shadow(color: Theme.Shadows.md, radius: 8, x: 0, y: 2)
    }
}

struct BouncyButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1.0)
            .animation(Theme.Animation.springBouncy, value: configuration.isPressed)
    }
}

extension View {
    func cardStyle() -> some View {
        modifier(CardStyle())
    }
}

// MARK: - Streak Badge Colors

func streakBadgeColor(for streak: Int) -> Color {
    switch streak {
    case 0:
        return Theme.Colors.textTertiary
    case 1..<7:
        return Theme.Colors.primary
    case 7..<14:
        return Theme.Colors.streakBronze
    case 14..<30:
        return Theme.Colors.streakSilver
    case 30..<100:
        return Theme.Colors.streakGold
    default:
        return Theme.Colors.streakPlatinum
    }
}
