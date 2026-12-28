import SwiftUI
import UIKit

struct ProfileView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerManager
    @Binding var path: [Route]

    @State private var mode: AuthMode = .login
    @State private var loginField = ""
    @State private var emailField = ""
    @State private var passwordField = ""
    @State private var firstNameField = ""
    @State private var lastNameField = ""
    @State private var alternateIconName: String?
    @State private var iconError: String?
    @State private var playlistTarget: Track?

    enum AuthMode {
        case login
        case register
    }

    private var favoriteTracks: [Track] {
        library.tracks.filter { session.favoriteIDs.contains($0.id) }
    }

    private var historyTracks: [Track] {
        library.orderedTracks(session.historyIDs)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Я")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .padding(.top, 8)

                if let user = session.user {
                    loggedInContent(user)
                } else {
                    authContent
                }

                iconCard
                infoCard
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 16)
        }
        .onAppear {
            alternateIconName = UIApplication.shared.alternateIconName
        }
        .sheet(item: $playlistTarget) { track in
            AddToPlaylistView(track: track)
                .environmentObject(theme)
                .environmentObject(session)
                .environmentObject(library)
        }
    }

    // MARK: - Форма входа / регистрации

    private var authContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                modeButton("Вход", active: mode == .login) { mode = .login; session.errorMessage = nil }
                modeButton("Регистрация", active: mode == .register) { mode = .register; session.errorMessage = nil }
            }

            if mode == .login {
                field("Логин или email", text: $loginField, secure: false, keyboard: .emailAddress)
                field("Пароль", text: $passwordField, secure: true, keyboard: .default)
            } else {
                field("Имя", text: $firstNameField, secure: false, keyboard: .default)
                field("Фамилия", text: $lastNameField, secure: false, keyboard: .default)
                field("Логин", text: $loginField, secure: false, keyboard: .default)
                field("Email", text: $emailField, secure: false, keyboard: .emailAddress)
                field("Пароль", text: $passwordField, secure: true, keyboard: .default)
            }

            if let err = session.errorMessage {
                Text(err)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Color(red: 0.75, green: 0.18, blue: 0.18))
            }

            Button {
                submitAuth()
            } label: {
                HStack {
                    Spacer()
                    if session.isBusy {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Text(mode == .login ? "Войти" : "Создать аккаунт")
                            .font(.system(size: 16, weight: .heavy))
                            .foregroundColor(.white)
                    }
                    Spacer()
                }
                .frame(height: 48)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(theme.c.green)
                )
            }
            .buttonStyle(.plain)
            .disabled(session.isBusy)

            Text("Войдите, чтобы синхронизировать избранное, плейлисты и историю между устройствами.")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(theme.c.muted)
        }
        .padding(14)
        .glassCard(radius: 20)
    }

    private func modeButton(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(active ? .white : theme.c.ink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(active ? theme.c.green : theme.c.inputBackground)
                )
        }
        .buttonStyle(.plain)
    }

    private func field(_ placeholder: String, text: Binding<String>, secure: Bool, keyboard: UIKeyboardType) -> some View {
        Group {
            if secure {
                SecureField(placeholder, text: text)
            } else {
                TextField(placeholder, text: text)
                    .keyboardType(keyboard)
            }
        }
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled(true)
        .font(.system(size: 15, weight: .semibold))
        .foregroundColor(theme.c.ink)
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(theme.c.inputBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(theme.c.line, lineWidth: 1)
        )
    }

    private func submitAuth() {
        Task {
            if mode == .login {
                let ok = await session.login(login: loginField, password: passwordField)
                if ok {
                    passwordField = ""
                }
            } else {
                let ok = await session.register(
                    login: loginField,
                    email: emailField,
                    password: passwordField,
                    firstName: firstNameField,
                    lastName: lastNameField
                )
                if ok {
                    passwordField = ""
                }
            }
        }
    }

    // MARK: - Профиль вошедшего пользователя

    @ViewBuilder
    private func loggedInContent(_ user: User) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [theme.c.coverBlue, theme.c.coverBlueDark]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Text(initials(for: user))
                    .font(.system(size: 21, weight: .heavy))
                    .foregroundColor(.white)
            }
            .frame(width: 64, height: 64)

            VStack(alignment: .leading, spacing: 3) {
                Text(user.name.isEmpty ? user.login : user.name)
                    .font(.system(size: 18, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .lineLimit(1)
                Text("@\(user.login)")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(theme.c.muted)
                Text(user.email)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(theme.c.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .glassCard(radius: 20)

        NavigationLink(value: Route.account) {
            HStack(spacing: 10) {
                Image(systemName: "person.crop.circle.badge.gearshape")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(theme.c.green)
                Text("Управлять аккаунтом")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(theme.c.ink)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(theme.c.muted)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 18)
        }
        .buttonStyle(.plain)

        HStack(spacing: 10) {
            statCard(value: "\(library.tracks.count)", title: "Треков")
            statCard(value: "\(favoriteTracks.count)", title: "В избранном")
            statCard(value: "\(session.playlists.count)", title: "Плейлистов")
        }

        HStack(spacing: 10) {
            NavigationLink(value: Route.favorites) {
                quickLink(icon: "star.fill", title: "Избранное")
            }
            .buttonStyle(.plain)
            NavigationLink(value: Route.dislikes) {
                quickLink(icon: "hand.thumbsdown.fill", title: "Дизлайки")
            }
            .buttonStyle(.plain)
        }

        if !historyTracks.isEmpty {
            SectionHeader(title: "История")
            LazyVStack(spacing: 8) {
                ForEach(historyTracks) { track in
                    TrackRowView(
                        track: track,
                        isCurrent: player.current?.id == track.id,
                        isPlaying: player.isPlaying && player.current?.id == track.id,
                        isLiked: session.isFavorite(track.id),
                        isDisliked: session.isDisliked(track.id),
                        onTap: { player.play(track, in: historyTracks) },
                        onLike: { Task { await session.toggleFavorite(track.id) } },
                        onDislike: { Task { await session.toggleDislike(track.id) } },
                        onAddToPlaylist: { playlistTarget = track }
                    )
                }
            }
        }

        Button {
            Task { await session.logout() }
        } label: {
            HStack {
                Spacer()
                Text("Выйти из аккаунта")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(Color(red: 0.75, green: 0.18, blue: 0.18))
                Spacer()
            }
            .frame(height: 46)
            .glassCard(radius: 18)
        }
        .buttonStyle(.plain)
    }

    private func initials(for user: User) -> String {
        let parts = user.name.split(separator: " ")
        let letters = parts.prefix(2).compactMap { $0.first }
        if letters.isEmpty {
            return String(user.login.prefix(2)).uppercased()
        }
        return String(letters).uppercased()
    }

    private func quickLink(icon: String, title: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(theme.c.green)
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(theme.c.ink)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .frame(maxWidth: .infinity)
        .glassCard(radius: 16)
    }

    private func statCard(value: String, title: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 20, weight: .heavy))
                .foregroundColor(theme.c.ink)
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(theme.c.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .glassCard(radius: 16)
    }

    // MARK: - Иконка приложения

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

    // MARK: - О приложении

    private var infoCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("ExplirM iOS")
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(theme.c.ink)
            Text("Версия 7.77.41 · SwiftUI-клиент")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(theme.c.muted)
            Text("Данные: m.explir.ru")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(theme.c.muted)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 20)
    }
}
