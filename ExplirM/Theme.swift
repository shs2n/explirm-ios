import SwiftUI

// MARK: - Версия

enum AppInfo {
    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = (info?["CFBundleShortVersionString"] as? String) ?? "7.8"
        let rev = (info?["CFBundleVersion"] as? String) ?? "3"
        return "\(short)(R\(rev))"
    }
}

// MARK: - Темы оформления

enum AppTheme: String, CaseIterable, Identifiable {
    case light
    case dark
    case oled

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: return "EM7 (Light)"
        case .dark: return "EM7 (Dark)"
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
    @Published var animations: Bool {
        didSet { UserDefaults.standard.set(animations, forKey: "st_animation") }
    }
    @Published var effects: Bool {
        didSet { UserDefaults.standard.set(effects, forKey: "st_effects") }
    }
    @Published var playbackMono: Bool {
        didSet { UserDefaults.standard.set(playbackMono, forKey: "st_playback_mono") }
    }
    @Published var bass: Double {
        didSet { UserDefaults.standard.set(bass, forKey: "st_bass") }
    }
    @Published var eqLow: Double {
        didSet { UserDefaults.standard.set(eqLow, forKey: "st_eq_low") }
    }
    @Published var eqMidLow: Double {
        didSet { UserDefaults.standard.set(eqMidLow, forKey: "st_eq_midlow") }
    }
    @Published var eqMid: Double {
        didSet { UserDefaults.standard.set(eqMid, forKey: "st_eq_mid") }
    }
    @Published var eqMidHigh: Double {
        didSet { UserDefaults.standard.set(eqMidHigh, forKey: "st_eq_midhigh") }
    }
    @Published var eqHigh: Double {
        didSet { UserDefaults.standard.set(eqHigh, forKey: "st_eq_high") }
    }

    init() {
        let d = UserDefaults.standard
        let raw = d.string(forKey: "explirm_appearance") ?? AppTheme.light.rawValue
        appearance = AppTheme(rawValue: raw) ?? .light
        animations = d.object(forKey: "st_animation") == nil ? true : d.bool(forKey: "st_animation")
        effects = d.object(forKey: "st_effects") == nil ? true : d.bool(forKey: "st_effects")
        playbackMono = d.bool(forKey: "st_playback_mono")
        bass = d.double(forKey: "st_bass")
        eqLow = d.double(forKey: "st_eq_low")
        eqMidLow = d.double(forKey: "st_eq_midlow")
        eqMid = d.double(forKey: "st_eq_mid")
        eqMidHigh = d.double(forKey: "st_eq_midhigh")
        eqHigh = d.double(forKey: "st_eq_high")
    }

    var c: Palette { Palette.make(appearance) }
    var colorScheme: ColorScheme { appearance == .light ? .light : .dark }

    var bassText: String {
        (bass > 0 ? "+" : "") + "\(Int(bass)) дБ"
    }

    func resetEqualizer() {
        eqLow = 0
        eqMidLow = 0
        eqMid = 0
        eqMidHigh = 0
        eqHigh = 0
    }

    func resetToDefaults() {
        appearance = .light
        animations = true
        effects = true
        playbackMono = false
        bass = 0
        resetEqualizer()
    }
}

// MARK: - Liquid Glass

/// Группирует стеклянные элементы, чтобы iOS 26 рисовал настоящий Liquid Glass (стекло не может семплировать стекло).
struct GlassGroup<Content: View>: View {
    let spacing: CGFloat?
    let content: Content

    init(spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

extension View {
    @ViewBuilder
    func glassCard(radius: CGFloat = 18) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            self
                .background(
                    .ultraThinMaterial,
                    in: RoundedRectangle(cornerRadius: radius, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .stroke(Color.white.opacity(0.18), lineWidth: 1)
                )
        }
    }

    @ViewBuilder
    func glassPill(radius: CGFloat = 27, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            if interactive {
                self.glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            } else {
                self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            }
        } else {
            self
                .background(
                    .ultraThinMaterial,
                    in: RoundedRectangle(cornerRadius: radius, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .stroke(Color.white.opacity(0.18), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.10), radius: 10, x: 0, y: 4)
        }
    }
}

// MARK: - Фон

struct AppBackground: View {
    @EnvironmentObject private var theme: ThemeStore

    var body: some View {
        ZStack {
            LinearGradient(
                gradient: Gradient(colors: [theme.c.bgTop, theme.c.bgBottom]),
                startPoint: .top,
                endPoint: .bottom
            )
            if theme.appearance != .oled {
                Circle()
                    .fill(theme.c.green.opacity(theme.c.isDark ? 0.16 : 0.10))
                    .frame(width: 320, height: 320)
                    .blur(radius: 90)
                    .offset(x: -150, y: -260)
                Circle()
                    .fill(theme.c.blue.opacity(theme.c.isDark ? 0.16 : 0.12))
                    .frame(width: 300, height: 300)
                    .blur(radius: 90)
                    .offset(x: 160, y: 280)
            }
        }
        .ignoresSafeArea()
    }
}
