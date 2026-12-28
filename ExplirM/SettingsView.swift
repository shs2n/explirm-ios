import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.dismiss) private var dismiss

    @State private var alternateIconName: String?
    @State private var iconError: String?

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Настройки")
                            .font(.system(size: 22, weight: .heavy))
                            .foregroundColor(theme.c.ink)
                        Spacer()
                        Button("Закрыть") { dismiss() }
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(theme.c.blue)
                    }
                    .padding(.top, 6)

                    appearanceCard
                    iconCard
                    dataCard
                    aboutCard
                }
                .padding(16)
            }
        }
        .preferredColorScheme(theme.colorScheme)
        .onAppear {
            alternateIconName = UIApplication.shared.alternateIconName
        }
    }

    // MARK: - Оформление

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Оформление")
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(theme.c.ink)
            HStack(spacing: 8) {
                ForEach(AppTheme.allCases) { item in
                    Button {
                        theme.appearance = item
                    } label: {
                        Text(item.title)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(theme.appearance == item ? .white : theme.c.ink)
                            .lineLimit(1)
                            .padding(.horizontal, 10)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(theme.appearance == item ? theme.c.green : theme.c.inputBackground)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(theme.appearance == item ? Color.clear : theme.c.line, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 20)
    }

    // MARK: - Иконка

    private var iconCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Иконка приложения")
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(theme.c.ink)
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
                    .foregroundColor(theme.c.muted)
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
                    .foregroundColor(selected ? Color.white : theme.c.ink)
                    .frame(width: 34, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(selected ? theme.c.green : theme.c.inputBackground)
                    )
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(theme.c.ink)
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(theme.c.green)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(selected ? theme.c.green : theme.c.line, lineWidth: 1.5)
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

    // MARK: - Данные

    private var dataCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Данные")
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(theme.c.ink)
            Button {
                session.resetLocalData()
            } label: {
                HStack {
                    Image(systemName: "trash")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Color(red: 0.75, green: 0.18, blue: 0.18))
                    Text("Сбросить локальные данные")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Color(red: 0.75, green: 0.18, blue: 0.18))
                    Spacer()
                }
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(theme.c.inputBackground)
                )
            }
            .buttonStyle(.plain)
            Text("Будут очищены локальное избранное, дизлайки, история, поиск и локальные плейлисты (если вы не вошли в аккаунт).")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(theme.c.muted)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 20)
    }

    // MARK: - О приложении

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("О приложении")
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(theme.c.ink)
            HStack {
                Text("Версия")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(theme.c.muted)
                Spacer()
                Text("7.77.41")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(theme.c.ink)
            }
            Button {
                if let url = URL(string: "https://t.me/em_conductionBot") {
                    UIApplication.shared.open(url)
                }
            } label: {
                HStack {
                    Text("EMBOT")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(theme.c.muted)
                    Spacer()
                    Text("Открыть бот")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(theme.c.blue)
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(theme.c.blue)
                }
            }
            .buttonStyle(.plain)
            HStack {
                Text("Сервер")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(theme.c.muted)
                Spacer()
                Text("m.explir.ru")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(theme.c.ink)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 20)
    }
}
