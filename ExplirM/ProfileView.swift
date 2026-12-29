import SwiftUI
import UIKit

struct ProfileView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerManager
    @Binding var path: [Route]

    @State private var playlistTarget: Track?

    private var favoriteTracks: [Track] {
        if !session.favoriteTracks.isEmpty { return session.favoriteTracks }
        return library.tracks.filter { session.favoriteIDs.contains($0.id) }
    }

    private var historyTracks: [Track] {
        library.orderedTracks(session.historyIDs)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            if let user = session.user {
                profileContent(user)
            } else {
                gateView
            }
        }
        .sheet(item: $playlistTarget) { track in
            AddToPlaylistView(track: track)
                .environmentObject(theme)
                .environmentObject(session)
                .environmentObject(library)
        }
    }

    // MARK: - Гость (как в веб-клиенте)

    private var gateView: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(theme.c.green.opacity(0.14))
                    .frame(width: 112, height: 112)
                Image(systemName: "person.crop.circle.badge.plus")
                    .font(.system(size: 60, weight: .regular))
                    .foregroundColor(theme.c.green)
            }
            .padding(.top, 36)

            Text("Используйте сервис полностью!\nВойдите или зарегистрируйте\nновую учетную запись в ExplirM!")
                .font(.system(size: 17, weight: .heavy))
                .foregroundColor(theme.c.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text("Зарегистрировать новый аккаунт\nпроще простого!\nЧтобы не терять важного!")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(theme.c.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 10) {
                Button {
                    path.append(.auth(false))
                } label: {
                    gateButton("Войти")
                }
                .buttonStyle(.plain)
                Button {
                    path.append(.auth(true))
                } label: {
                    gateButton("Регистрация")
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
    }

    private func gateButton(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 16, weight: .heavy))
            .foregroundColor(theme.c.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .glassPill(radius: 25, interactive: true)
    }

    // MARK: - Профиль (как в веб-клиенте)

    @ViewBuilder
    private func profileContent(_ user: User) -> some View {
        let name = user.name.isEmpty ? user.login : user.name
        VStack(alignment: .leading, spacing: 14) {
            Button {
                path.append(.accountMenu)
            } label: {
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
                        Text(initial(for: name))
                            .font(.system(size: 22, weight: .heavy))
                            .foregroundColor(.white)
                    }
                    .frame(width: 64, height: 64)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(name)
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
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(theme.c.muted)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(radius: 20)
            }
            .buttonStyle(.plain)

            HStack {
                Text("Избранное")
                    .font(.system(size: 18, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                Spacer()
                Button("Все") {
                    path.append(.favorites)
                }
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(theme.c.blue)
                .buttonStyle(.plain)
            }
            .padding(.top, 2)

            favoritesPanel

            HStack {
                Text("Дизлайки")
                    .font(.system(size: 18, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                Spacer()
                Button("Все") {
                    path.append(.dislikes)
                }
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(theme.c.blue)
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .frame(height: 48)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 18)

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
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 16)
    }

    @ViewBuilder
    private var favoritesPanel: some View {
        let favs = Array(favoriteTracks.prefix(15))
        if favs.isEmpty {
            Text("Пока нет любимых треков")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(theme.c.muted)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(radius: 18)
        } else {
            let pages: [[Track]] = stride(from: 0, to: favs.count, by: 3).map { Array(favs[$0..<min($0 + 3, favs.count)]) }
            TabView {
                ForEach(Array(pages.enumerated()), id: \.offset) { _, page in
                    VStack(spacing: 8) {
                        ForEach(page) { track in
                            MeTrackCard(track: track) {
                                player.play(track, in: favoriteTracks)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 2)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: pages.count > 1 ? .automatic : .never))
            .frame(height: favoritePanelHeight(favs.count))
        }
    }

    private func favoritePanelHeight(_ count: Int) -> CGFloat {
        let rows = min(3, max(1, count))
        return CGFloat(rows) * 64 + CGFloat(max(0, rows - 1)) * 8 + (count > 3 ? 26 : 0)
    }

    private func initial(for name: String) -> String {
        let parts = name.split(separator: " ").filter { !$0.isEmpty }
        if let first = parts.first?.first { return String(first).uppercased() }
        return "A"
    }
}

// MARK: - Карточка трека для «Я» (как в веб-клиенте)

struct MeTrackCard: View {
    @EnvironmentObject private var theme: ThemeStore
    let track: Track
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                CoverView(url: APIClient.coverURL(track.cover), size: 46, radius: 10)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(track.title)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(theme.c.ink)
                            .lineLimit(1)
                        if let tag = TAQTag.normalize(track.taq) {
                            TAQBadge(tag: tag)
                        }
                    }
                    Text(track.artist)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(theme.c.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(formatTime(track.durationValue))
                    .font(.system(size: 12, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(theme.c.ink)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 16)
        }
        .buttonStyle(.plain)
        .trackContextMenu(track)
    }
}
