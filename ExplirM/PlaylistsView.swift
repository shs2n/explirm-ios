import SwiftUI

struct PlaylistsView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerManager
    @Binding var path: [Route]

    @State private var showCreate = false
    @State private var newName = ""
    @State private var renameTarget: Playlist?
    @State private var renameName = ""
    @State private var playlistTarget: Track?

    private var favoriteTracks: [Track] {
        library.tracks.filter { session.favoriteIDs.contains($0.id) }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Плейлисты")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .padding(.top, 8)

                // Избранное
                SectionHeader(title: "Избранное · \(favoriteTracks.count)", actionTitle: "Все") {
                    path.append(.favorites)
                }
                if favoriteTracks.isEmpty {
                    EmptyCard(text: "Пока нет любимых треков. Отмечайте звёздочкой — они появятся здесь.")
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(Array(favoriteTracks.prefix(3))) { track in
                            TrackRowView(
                                track: track,
                                isCurrent: player.current?.id == track.id,
                                isPlaying: player.isPlaying && player.current?.id == track.id,
                                isLiked: true,
                                isDisliked: session.isDisliked(track.id),
                                onTap: { player.play(track, in: favoriteTracks) },
                                onLike: { Task { await session.toggleFavorite(track.id) } },
                                onDislike: { Task { await session.toggleDislike(track.id) } },
                                onAddToPlaylist: { playlistTarget = track }
                            )
                        }
                    }
                }

                // Мои плейлисты
                SectionHeader(title: "Мои плейлисты", actionTitle: "+ Создать") {
                    showCreate = true
                }
                if session.playlists.isEmpty {
                    EmptyCard(text: "Плейлистов пока нет. Нажмите «+ Создать», чтобы собрать свой.")
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(session.playlists) { pl in
                            NavigationLink(value: Route.playlist(pl.id)) {
                                playlistRow(pl)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button {
                                    renameTarget = pl
                                    renameName = pl.name
                                } label: {
                                    Label("Переименовать", systemImage: "pencil")
                                }
                                Button(role: .destructive) {
                                    Task { await session.deletePlaylist(id: pl.id) }
                                } label: {
                                    Label("Удалить", systemImage: "trash")
                                }
                            }
                        }
                    }
                }

                if !session.isLoggedIn {
                    EmptyCard(text: "Избранное, история и плейлисты сохраняются на устройстве. Войдите в аккаунт во вкладке «Я», чтобы синхронизировать их между устройствами.")
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 16)
        }
        .alert("Новый плейлист", isPresented: $showCreate) {
            TextField("Название", text: $newName)
            Button("Создать") {
                let title = newName
                newName = ""
                Task { await session.createPlaylist(name: title) }
            }
            Button("Отмена", role: .cancel) { newName = "" }
        } message: {
            Text("Введите название плейлиста")
        }
        .alert("Переименовать", isPresented: Binding(get: { renameTarget != nil }, set: { if !$0 { renameTarget = nil } })) {
            TextField("Название", text: $renameName)
            Button("Сохранить") {
                if let target = renameTarget {
                    let name = renameName
                    renameTarget = nil
                    Task { await session.renamePlaylist(id: target.id, name: name) }
                }
            }
            Button("Отмена", role: .cancel) { renameTarget = nil }
        }
        .sheet(item: $playlistTarget) { track in
            AddToPlaylistView(track: track)
                .environmentObject(theme)
                .environmentObject(session)
                .environmentObject(library)
        }
    }

    private func playlistRow(_ pl: Playlist) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [theme.c.coverBlue, theme.c.coverBlueDark]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "music.note.list")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white.opacity(0.92))
            }
            .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 3) {
                Text(pl.name)
                    .font(.system(size: 15.5, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .lineLimit(1)
                Text("Треков: \(pl.trackIDs.count)")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(theme.c.muted)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(theme.c.muted)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 18)
    }
}

// MARK: - Добавление в плейлист

struct AddToPlaylistView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.dismiss) private var dismiss

    let track: Track
    @State private var newName = ""
    @State private var showCreate = false

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("В плейлист")
                            .font(.system(size: 20, weight: .heavy))
                            .foregroundColor(theme.c.ink)
                        Spacer()
                        Button("Закрыть") { dismiss() }
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(theme.c.blue)
                    }
                    .padding(.top, 6)

                    HStack(spacing: 10) {
                        CoverView(url: APIClient.coverURL(track.cover), size: 46, radius: 10)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.title)
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundColor(theme.c.ink)
                                .lineLimit(1)
                            Text(track.artist)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(theme.c.muted)
                                .lineLimit(1)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard(radius: 16)

                    Button {
                        showCreate = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(theme.c.green)
                            Text("Новый плейлист")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(theme.c.ink)
                            Spacer()
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassCard(radius: 16)
                    }
                    .buttonStyle(.plain)

                    if session.playlists.isEmpty {
                        EmptyCard(text: "Плейлистов пока нет — создайте первый.")
                    } else {
                        VStack(spacing: 8) {
                            ForEach(session.playlists) { pl in
                                let contains = pl.trackIDs.contains(track.id)
                                Button {
                                    Task {
                                        if contains {
                                            await session.removeFromPlaylist(playlistId: pl.id, trackId: track.id)
                                        } else {
                                            await session.addToPlaylist(playlistId: pl.id, trackId: track.id)
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: contains ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 20, weight: .semibold))
                                            .foregroundColor(contains ? theme.c.green : theme.c.muted.opacity(0.7))
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(pl.name)
                                                .font(.system(size: 15, weight: .bold))
                                                .foregroundColor(theme.c.ink)
                                                .lineLimit(1)
                                            Text("Треков: \(pl.trackIDs.count)")
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundColor(theme.c.muted)
                                        }
                                        Spacer()
                                    }
                                    .padding(12)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .glassCard(radius: 16)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
        .preferredColorScheme(theme.colorScheme)
        .alert("Новый плейлист", isPresented: $showCreate) {
            TextField("Название", text: $newName)
            Button("Создать") {
                let title = newName
                newName = ""
                Task { await session.createPlaylist(name: title) }
            }
            Button("Отмена", role: .cancel) { newName = "" }
        }
    }
}
