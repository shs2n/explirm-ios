import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var player: PlayerManager
    @Binding var path: [Route]
    @State private var showVersionSheet = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                versionPlaque

                if let info = player.continueInfo {
                    continueCard(info.track, position: info.position, duration: info.duration)
                }

                if library.isLoading && library.tracks.isEmpty {
                    LoadingCard(text: "Загрузка библиотеки…")
                } else if let err = library.errorText, library.tracks.isEmpty {
                    EmptyCard(text: err)
                } else {
                    albumsSection
                    singlesSection
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .refreshable {
            await library.load(force: true)
        }
        .sheet(isPresented: $showVersionSheet) {
            VersionSheet()
                .environmentObject(theme)
        }
    }

    // MARK: - Плашка версии

    private var versionPlaque: some View {
        Button {
            showVersionSheet = true
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .stroke(theme.c.green.opacity(0.5), lineWidth: 1.5)
                        .frame(width: 20, height: 20)
                    Circle()
                        .fill(theme.c.green)
                        .frame(width: 8, height: 8)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("Новая, свежая, \(AppInfo.version)!")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                    Text("Нажмите, чтобы узнать подробности")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(theme.c.muted)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 16)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Продолжить прослушивание

    private func continueCard(_ track: Track, position: Double, duration: Double) -> some View {
        let pct = duration > 0 ? max(0, min(1, position / duration)) : 0
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Продолжить")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(theme.c.muted)
                Spacer()
                Text("\(formatTime(position)) / \(formatTime(duration))")
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundColor(theme.c.muted)
            }
            Button {
                player.resumeLastPlayed()
            } label: {
                HStack(spacing: 10) {
                    CoverView(url: APIClient.coverURL(track.cover), size: 56, radius: 14)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(track.title)
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundColor(theme.c.ink)
                                .lineLimit(1)
                            if let tag = TAQTag.normalize(track.taq) {
                                TAQBadge(tag: tag)
                            }
                        }
                        Text(track.artist)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(theme.c.muted)
                            .lineLimit(1)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(theme.c.muted.opacity(0.25))
                                Capsule().fill(theme.c.green)
                                    .frame(width: max(0, geo.size.width * CGFloat(pct)))
                            }
                        }
                        .frame(height: 4)
                        .padding(.top, 3)
                    }
                    Image(systemName: "play.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(theme.c.green)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .glassCard(radius: 18)
    }

    // MARK: - Секции

    private var albumsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Альбомы", actionTitle: "Все") {
                path.append(.allAlbums)
            }
            if let album = library.albums.first {
                NavigationLink(value: Route.album(album.id)) {
                    AlbumCardView(album: album)
                }
                .buttonStyle(.plain)
            } else {
                EmptyCard(text: "Пока нет альбомов")
            }
        }
    }

    private var singlesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Синглы", actionTitle: "Все") {
                path.append(.allSingles)
            }
            if let track = library.singles.first {
                Button {
                    player.play(track, in: library.singles)
                } label: {
                    singleCard(track)
                }
                .buttonStyle(.plain)
            } else {
                EmptyCard(text: "Пока нет синглов")
            }
        }
    }

    private func singleCard(_ track: Track) -> some View {
        HStack(spacing: 12) {
            CoverView(url: APIClient.coverURL(track.cover), size: 70, radius: 14)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(track.title)
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                        .lineLimit(1)
                    if let tag = TAQTag.normalize(track.taq) {
                        TAQBadge(tag: tag)
                    }
                }
                Text(track.artist)
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(formatTime(track.durationValue))
                .font(.system(size: 13, weight: .heavy))
                .monospacedDigit()
                .foregroundColor(theme.c.ink)
                .padding(.bottom, 2)
        }
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 18)
    }
}

// MARK: - О версии

struct VersionSheet: View {
    @EnvironmentObject private var theme: ThemeStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("ExplirM \(AppInfo.version)")
                            .font(.system(size: 22, weight: .heavy))
                            .foregroundColor(theme.c.ink)
                        Spacer()
                        Button("Закрыть") { dismiss() }
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(theme.c.blue)
                    }
                    .padding(.top, 6)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Что нового")
                            .font(.system(size: 16, weight: .heavy))
                            .foregroundColor(theme.c.ink)
                        bullet("Полностью нативный SwiftUI-клиент без WebView")
                        bullet("Liquid Glass-панели на iOS 26")
                        bullet("Настройки как в вебе: память, загрузки, настройки клиента, обновления")
                        bullet("Вкладка «Я» как в вебе: вход, регистрация, профиль, избранное, дизлайки")
                        bullet("Плеер: очередь, перемешивание, повтор, фон и Now Playing")
                        bullet("Аккаунт: вход, регистрация, профиль, смена пароля")
                        bullet("Поиск по серверу: треки, альбомы, исполнители")
                        bullet("Темы оформления: EM7 (Light), EM7 (Dark), EM7 (OLED)")
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard(radius: 18)

                    Text("Данные: m.explir.ru")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(theme.c.muted)
                }
                .padding(16)
            }
        }
        .preferredColorScheme(theme.colorScheme)
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(theme.c.green)
                .frame(width: 6, height: 6)
                .padding(.top, 6)
            Text(text)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(theme.c.ink)
        }
    }
}
