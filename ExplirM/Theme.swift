import SwiftUI

// MARK: - Темы оформления

enum AppTheme: String, CaseIterable, Identifiable {
    case light
    case dark
    case oled

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: return "Светлая"
        case .dark: return "Тёмная"
        case .oled: return "EM7 (OLED)"
        }
    }
}

struct Palette {
    let ink: Color
    let muted: Color
    let line: Color
    let green: Color
    let greenLight: Color
    let blue: Color
    let link: Color
    let bgTop: Color
    let bgBottom: Color
    let cardTop: Color
    let cardBottom: Color
    let cardBorder: Color
    let blueBorder: Color
    let coverBlue: Color
    let coverBlueDark: Color
    let inputBackground: Color
    let isDark: Bool

    static func make(_ theme: AppTheme) -> Palette {
        switch theme {
        case .light:
            return Palette(
                ink: Color(red: 0.05, green: 0.05, blue: 0.05),
                muted: Color(red: 0.28, green: 0.34, blue: 0.40),
                line: Color(red: 0.47, green: 0.49, blue: 0.53).opacity(0.4),
                green: Color(red: 0.18, green: 0.49, blue: 0.36),
                greenLight: Color(red: 0.24, green: 0.58, blue: 0.44),
                blue: Color(red: 0.22, green: 0.62, blue: 0.88),
                link: Color(red: 0.23, green: 0.62, blue: 0.88),
                bgTop: Color(red: 0.98, green: 0.99, blue: 1.0),
                bgBottom: Color(red: 0.93, green: 0.96, blue: 0.99),
                cardTop: Color.white,
                cardBottom: Color(red: 0.97, green: 0.98, blue: 0.99),
                cardBorder: Color(red: 0.60, green: 0.63, blue: 0.66),
                blueBorder: Color(red: 0.50, green: 0.82, blue: 0.95),
                coverBlue: Color(red: 0.36, green: 0.56, blue: 0.90),
                coverBlueDark: Color(red: 0.26, green: 0.44, blue: 0.77),
                inputBackground: Color(red: 0.95, green: 0.97, blue: 0.99),
                isDark: false
            )
        case .dark:
            return Palette(
                ink: Color(red: 0.92, green: 0.96, blue: 1.0),
                muted: Color(red: 0.56, green: 0.69, blue: 0.79),
                line: Color(red: 0.25, green: 0.31, blue: 0.37),
                green: Color(red: 0.25, green: 0.69, blue: 0.48),
                greenLight: Color(red: 0.31, green: 0.77, blue: 0.55),
                blue: Color(red: 0.22, green: 0.66, blue: 0.91),
                link: Color(red: 0.35, green: 0.74, blue: 0.97),
                bgTop: Color(red: 0.07, green: 0.09, blue: 0.11),
                bgBottom: Color(red: 0.11, green: 0.14, blue: 0.17),
                cardTop: Color(red: 0.14, green: 0.17, blue: 0.20),
                cardBottom: Color(red: 0.12, green: 0.15, blue: 0.18),
                cardBorder: Color(red: 0.20, green: 0.26, blue: 0.31),
                blueBorder: Color(red: 0.17, green: 0.37, blue: 0.48),
                coverBlue: Color(red: 0.36, green: 0.56, blue: 0.90),
                coverBlueDark: Color(red: 0.20, green: 0.35, blue: 0.64),
                inputBackground: Color(red: 0.10, green: 0.13, blue: 0.16),
                isDark: true
            )
        case .oled:
            return Palette(
                ink: Color(red: 0.96, green: 0.96, blue: 0.96),
                muted: Color(red: 0.62, green: 0.62, blue: 0.62),
                line: Color(red: 0.18, green: 0.18, blue: 0.18),
                green: Color(red: 0.31, green: 0.78, blue: 0.55),
                greenLight: Color(red: 0.38, green: 0.85, blue: 0.62),
                blue: Color(red: 0.24, green: 0.68, blue: 0.93),
                link: Color(red: 0.35, green: 0.74, blue: 0.97),
                bgTop: Color.black,
                bgBottom: Color.black,
                cardTop: Color(red: 0.05, green: 0.05, blue: 0.05),
                cardBottom: Color(red: 0.03, green: 0.03, blue: 0.03),
                cardBorder: Color(red: 0.15, green: 0.15, blue: 0.15),
                blueBorder: Color(red: 0.22, green: 0.22, blue: 0.22),
                coverBlue: Color(red: 0.30, green: 0.42, blue: 0.66),
                coverBlueDark: Color(red: 0.16, green: 0.24, blue: 0.42),
                inputBackground: Color(red: 0.06, green: 0.06, blue: 0.06),
                isDark: true
            )
        }
    }
}

final class ThemeStore: ObservableObject {
    @Published var appearance: AppTheme {
        didSet { UserDefaults.standard.set(appearance.rawValue, forKey: "explirm_appearance") }
    }

    init() {
        let raw = UserDefaults.standard.string(forKey: "explirm_appearance") ?? AppTheme.light.rawValue
        appearance = AppTheme(rawValue: raw) ?? .light
    }

    var c: Palette { Palette.make(appearance) }
    var colorScheme: ColorScheme { appearance == .light ? .light : .dark }
}

// MARK: - Фон и стекло

struct AppBackground: View {
    @EnvironmentObject private var theme: ThemeStore

    var body: some View {
        LinearGradient(
            gradient: Gradient(colors: [theme.c.bgTop, theme.c.bgBottom]),
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}

struct GlassCardModifier: ViewModifier {
    var radius: CGFloat = 18
    @EnvironmentObject private var theme: ThemeStore

    func body(content: Content) -> some View {
        let c = theme.c
        content
            .background(
                LinearGradient(gradient: Gradient(colors: [c.cardTop, c.cardBottom]), startPoint: .top, endPoint: .bottom)
                    .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(c.cardBorder.opacity(0.8), lineWidth: 1.2)
            )
            .shadow(color: Color.black.opacity(c.isDark ? 0.35 : 0.08), radius: 8, x: 0, y: 4)
    }
}

struct GlassPillModifier: ViewModifier {
    var radius: CGFloat = 27
    @EnvironmentObject private var theme: ThemeStore

    func body(content: Content) -> some View {
        let c = theme.c
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(
                            LinearGradient(
                                gradient: Gradient(colors: [c.cardTop.opacity(0.86), c.cardBottom.opacity(0.70)]),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(c.line, lineWidth: 1.1)
            )
            .shadow(color: Color.black.opacity(c.isDark ? 0.4 : 0.10), radius: 10, x: 0, y: 5)
    }
}

extension View {
    func glassCard(radius: CGFloat = 18) -> some View {
        modifier(GlassCardModifier(radius: radius))
    }

    func glassPill(radius: CGFloat = 27) -> some View {
        modifier(GlassPillModifier(radius: radius))
    }
}
