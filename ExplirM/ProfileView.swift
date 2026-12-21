import SwiftUI
import UIKit

struct ProfileView: View {
    @EnvironmentObject private var player: PlayerManager
    @State private var alternateIconName: String?
    @State private var iconError: String?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Я")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundColor(Theme.ink)
                    .padding(.top, 8)

                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [Theme.coverBlue, Theme.coverBlueDark]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        Text("EM")
                            .font(.system(size: 22, weight: .heavy))
                            .italic()
                            .foregroundColor(.white)
                    }
                    .frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Гость")
                            .font(.system(size: 18, weight: .heavy))
                            .foregroundColor(Theme.ink)
                        Text("Локальный профиль")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.muted)
                    }
                    Spacer()
                }
                .padding(14)
                .glassCard(radius: 20)

                HStack(spacing: 10) {
                    statCard(value: "\(player.tracks.count)", title: "Треков")
                    statCard(value: "\(player.liked.count)", title: "В избранном")
                    statCard(value: "\(player.albums.count)", title: "Альбомов")
                }

                iconCard

                VStack(alignment: .leading, spacing: 6) {
                    Text("ExplirM iOS")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(Theme.ink)
                    Text("Версия 7.77.41 · SwiftUI-клиент")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.muted)
                    Text("Данные: m.explir.ru")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.muted)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(radius: 20)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
        }
        .onAppear {
            alternateIconName = UIApplication.shared.alternateIconName
        }
    }

    private var iconCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Иконка приложения")
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(Theme.ink)
            HStack(spacing: 10) {
                iconOption(title: "Классика", badge: "EM", selected: alternateIconName == nil) {
                    applyIcon(nil)
                }
                iconOption(title: "ELEXOR", badge: "EX", selected: alternateIconName == "AppIcon-Elexor") {
                    applyIcon("AppIcon-Elexor")
                }
            }
            if let iconError = iconError {
                Text(iconError)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.muted)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 20)
    }

    private func iconOption(title: String, badge: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(badge)
                    .font(.system(size: 13, weight: .heavy))
                    .italic()
                    .foregroundColor(selected ? Color.white : Theme.ink)
                    .frame(width: 34, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(selected ? Theme.green : Color(white: 0.93))
                    )
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Theme.ink)
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(Theme.green)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(selected ? Theme.green : Theme.line.opacity(0.6), lineWidth: 1.5)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func applyIcon(_ name: String?) {
        let app = UIApplication.shared
        guard app.supportsAlternateIcons else {
            iconError = "Смена иконки недоступна на этом устройстве"
            return
        }
        app.setAlternateIconName(name) { error in
            DispatchQueue.main.async {
                if let error = error {
                    iconError = "Не удалось сменить иконку: \(error.localizedDescription)"
                } else {
                    alternateIconName = app.alternateIconName
                    iconError = nil
                }
            }
        }
    }

    private func statCard(value: String, title: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 20, weight: .heavy))
                .foregroundColor(Theme.ink)
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .glassCard(radius: 16)
    }
}
