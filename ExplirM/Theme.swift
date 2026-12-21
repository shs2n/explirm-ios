import SwiftUI

enum Theme {
    static let ink = Color(red: 0.05, green: 0.05, blue: 0.05)
    static let muted = Color(red: 0.32, green: 0.36, blue: 0.42)
    static let line = Color(red: 0.60, green: 0.63, blue: 0.66)
    static let green = Color(red: 0.18, green: 0.49, blue: 0.36)
    static let greenLight = Color(red: 0.24, green: 0.58, blue: 0.44)
    static let blue = Color(red: 0.22, green: 0.62, blue: 0.88)
    static let bgTop = Color(red: 0.93, green: 0.94, blue: 0.96)
    static let bgBottom = Color(red: 0.88, green: 0.90, blue: 0.93)
    static let coverBlue = Color(red: 0.36, green: 0.55, blue: 0.86)
    static let coverBlueDark = Color(red: 0.20, green: 0.35, blue: 0.64)

    static var background: some View {
        LinearGradient(
            gradient: Gradient(colors: [bgTop, bgBottom]),
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}

struct GlassCardModifier: ViewModifier {
    var radius: CGFloat = 18

    func body(content: Content) -> some View {
        content
            .background(
                LinearGradient(
                    gradient: Gradient(colors: [Color.white, Color(red: 0.97, green: 0.98, blue: 0.99)]),
                    startPoint: .top,
                    endPoint: .bottom
                )
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Theme.line.opacity(0.9), lineWidth: 1.2)
            )
            .shadow(color: Color.black.opacity(0.08), radius: 8, x: 0, y: 4)
    }
}

extension View {
    func glassCard(radius: CGFloat = 18) -> some View {
        modifier(GlassCardModifier(radius: radius))
    }
}
