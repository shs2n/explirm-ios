import SwiftUI
import UIKit

// MARK: - Маршрутизация

struct RouteView: View {
    let route: Route
    @Binding var path: [Route]

    var body: some View {
        Group {
            switch route {
            case .album(let id):
                AlbumDetailView(albumId: id)
            case .artist(let id):
                ArtistDetailView(artistId: id)
            case .playlist(let id):
                PlaylistDetailView(playlistId: id)
            case .favorites:
                FavoritesView()
            case .dislikes:
                DislikesView()
            case .account, .accountSettings:
                AccountSettingsView(path: $path)
            case .accountMenu:
                AccountMenuView(path: $path)
            case .auth(let register):
                AuthView(register: register, path: $path)
            case .allAlbums:
                AllAlbumsView()
            case .allSingles:
                AllSinglesView()
            case .settings(let page):
                SettingsPageView(page: page, path: $path)
            case .packageInfo:
                PackageInfoView()
            case .updateDetails(let info):
                UpdateDetailsView(info: info)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

// MARK: - Поле ввода

struct LabeledField: View {
    @EnvironmentObject private var theme: ThemeStore
    let placeholder: String
    @Binding var text: String
    var secure: Bool = false
    var keyboard: UIKeyboardType = .default

    var body: some View {
        Group {
            if secure {
                SecureField(placeholder, text: $text)
            } else {
                TextField(placeholder, text: $text)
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
}

// MARK: - Альбом

struct AlbumDetailView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var player: PlayerManager
    let albumId: String

    @State private var album: Album?
    @State private var tracks: [Track] = []
    @State private var loading = true
    @State private var playlistTarget: Track?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                if loading {
                    LoadingCard(text: "Загрузка альбома…")
                } else if let album = album {
                    header(album)
                    if tracks.isEmpty {
                        EmptyCard(text: "В альбоме пока нет треков")
                    } else {
                        LazyVStack(spacing: 8) {
                            ForEach(tracks) { track in
                                TrackRowView(
                                    track: track,
                                    isCurrent: player.current?.id == track.id,
                                    isPlaying: player.isPlaying && player.current?.id == track.id,
                                    isLiked: session.isFavorite(track.id),
                                    isDisliked: session.isDisliked(track.id),
                                    onTap: { player.play(track, in: tracks) },
                                    onLike: { Task { await session.toggleFavorite(track.id) } },
                                    onDislike: { Task { await session.toggleDislike(track.id) } },
                                    onAddToPlaylist: { playlistTarget = track }
                                )
                            }
                        }
                    }
                } else {
                    EmptyCard(text: "Альбом недоступен")
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .task { await load() }
        .sheet(item: $playlistTarget) { track in
            AddToPlaylistView(track: track)
                .environmentObject(theme)
                .environmentObject(session)
                .environmentObject(library)
        }
    }

    private func load() async {
        loading = true
        do {
            let a = try await APIClient.shared.album(id: albumId)
            album = a
            if let list = a.tracks, !list.isEmpty {
                tracks = list
            } else {
                tracks = library.albumTracks(a)
            }
        } catch {
            if let local = library.album(by: albumId) {
                album = local
                tracks = library.albumTracks(local)
            }
        }
        loading = false
    }

    private func header(_ album: Album) -> some View {
        VStack(spacing: 12) {
            HStack {
                Spacer()
                CoverView(url: APIClient.coverURL(album.cover_url), size: 200, radius: 24)
                    .shadow(color: Color.black.opacity(0.15), radius: 14, x: 0, y: 8)
                Spacer()
            }
            VStack(spacing: 4) {
                Text(album.name)
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .multilineTextAlignment(.center)
                Text(album.artists?.isEmpty == false ? album.artists! : "Исполнитель")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(theme.c.muted)
                    .multilineTextAlignment(.center)
                Text("Треков: \(tracks.count)")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(theme.c.muted)
            }
            if !tracks.isEmpty {
                HStack(spacing: 10) {
                    actionButton(title: "Слушать", icon: "play.fill") {
                        if let first = tracks.first { player.play(first, in: tracks) }
                    }
                    actionButton(title: "Перемешать", icon: "shuffle") {
                        player.shuffleEnabled = true
                        if let random = tracks.randomElement() { player.play(random, in: tracks) }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(14)
        .glassCard(radius: 22)
    }

    private func actionButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .bold))
                Text(title)
                    .font(.system(size: 14, weight: .bold))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(theme.c.green)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Исполнитель

struct ArtistDetailView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var player: PlayerManager
    let artistId: String

    @State private var artist: Artist?
    @State private var tracks: [Track] = []
    @State private var albums: [Album] = []
    @State private var loading = true
    @State private var playlistTarget: Track?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                if loading {
                    LoadingCard(text: "Загрузка исполнителя…")
                } else if let artist = artist {
                    header(artist)
                    if !albums.isEmpty {
                        SectionHeader(title: "Альбомы")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(albums) { album in
                                    NavigationLink(value: Route.album(album.id)) {
                                        VStack(alignment: .leading, spacing: 4) {
                                            CoverView(url: APIClient.coverURL(album.cover_url), size: 120, radius: 16)
                                            Text(album.name)
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundColor(theme.c.ink)
                                                .lineLimit(1)
                                        }
                                        .frame(width: 120, alignment: .leading)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    SectionHeader(title: "Треки · \(tracks.count)")
                    if tracks.isEmpty {
                        EmptyCard(text: "Треков пока нет")
                    } else {
                        LazyVStack(spacing: 8) {
                            ForEach(tracks) { track in
                                TrackRowView(
                                    track: track,
                                    isCurrent: player.current?.id == track.id,
                                    isPlaying: player.isPlaying && player.current?.id == track.id,
                                    isLiked: session.isFavorite(track.id),
                                    isDisliked: session.isDisliked(track.id),
                                    onTap: { player.play(track, in: tracks) },
                                    onLike: { Task { await session.toggleFavorite(track.id) } },
                                    onDislike: { Task { await session.toggleDislike(track.id) } },
                                    onAddToPlaylist: { playlistTarget = track }
                                )
                            }
                        }
                    }
                } else {
                    EmptyCard(text: "Исполнитель не найден")
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .task { await load() }
        .sheet(item: $playlistTarget) { track in
            AddToPlaylistView(track: track)
                .environmentObject(theme)
                .environmentObject(session)
                .environmentObject(library)
        }
    }

    private func load() async {
        loading = true
        do {
            let res = try await APIClient.shared.artist(id: artistId)
            artist = res.artist
            tracks = res.tracks ?? []
            albums = res.albums ?? []
        } catch {
            if let localArtist = library.artists.first(where: { $0.id == artistId || $0.name == artistId }) {
                artist = localArtist
                let name = localArtist.name
                tracks = library.tracks.filter { $0.artist.localizedCaseInsensitiveContains(name) }
                albums = library.albums.filter { ($0.artists ?? "").localizedCaseInsensitiveContains(name) }
            }
        }
        loading = false
    }

    private func header(_ artist: Artist) -> some View {
        HStack(spacing: 14) {
            CoverView(url: APIClient.coverURL(artist.photo), size: 80, radius: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(artist.name)
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                if let c = artist.tracks_count {
                    Text("Треков: \(c)")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(theme.c.muted)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .glassCard(radius: 20)
    }
}

// MARK: - Плейлист

struct PlaylistDetailView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerManager
    let playlistId: Int

    private var playlist: Playlist? {
        session.playlists.first { $0.id == playlistId }
    }

    private var tracks: [Track] {
        guard let pl = playlist else { return [] }
        return library.orderedTracks(pl.trackIDs)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                if let pl = playlist {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(pl.name)
                            .font(.system(size: 24, weight: .heavy))
                            .foregroundColor(theme.c.ink)
                        Text("Треков: \(pl.trackIDs.count)")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(theme.c.muted)
                        if !tracks.isEmpty {
                            HStack(spacing: 10) {
                                Button {
                                    if let first = tracks.first { player.play(first, in: tracks) }
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "play.fill")
                                        Text("Слушать")
                                    }
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 40)
                                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(theme.c.green))
                                }
                                .buttonStyle(.plain)

                                Button {
                                    player.shuffleEnabled = true
                                    if let random = tracks.randomElement() { player.play(random, in: tracks) }
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "shuffle")
                                        Text("Перемешать")
                                    }
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(theme.c.ink)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 40)
                                    .glassCard(radius: 20)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.top, 8)

                    if tracks.isEmpty {
                        EmptyCard(text: "В плейлисте пока нет треков. Добавьте их из меню трека (удерживайте трек → «В плейлист…»).")
                    } else {
                        LazyVStack(spacing: 8) {
                            ForEach(tracks) { track in
                                TrackRowView(
                                    track: track,
                                    isCurrent: player.current?.id == track.id,
                                    isPlaying: player.isPlaying && player.current?.id == track.id,
                                    isLiked: session.isFavorite(track.id),
                                    isDisliked: session.isDisliked(track.id),
                                    onTap: { player.play(track, in: tracks) },
                                    onLike: { Task { await session.toggleFavorite(track.id) } },
                                    onDislike: { Task { await session.toggleDislike(track.id) } },
                                    onRemove: {
                                        Task { await session.removeFromPlaylist(playlistId: playlistId, trackId: track.id) }
                                    }
                                )
                            }
                        }
                    }
                } else {
                    EmptyCard(text: "Плейлист не найден")
                        .padding(.top, 8)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 16)
        }
    }
}

// MARK: - Избранное

struct FavoritesView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerManager

    private var tracks: [Track] {
        if !session.favoriteTracks.isEmpty { return session.favoriteTracks }
        return library.tracks.filter { session.favoriteIDs.contains($0.id) }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text("Все избранные")
                        .font(.system(size: 22, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                    Spacer()
                    if !tracks.isEmpty {
                        Button {
                            library.startBatchDownload(tracks)
                        } label: {
                            ZStack {
                                Circle().stroke(theme.c.muted.opacity(0.3), lineWidth: 3)
                                if library.batchActive && library.batchTotal > 0 {
                                    Circle()
                                        .trim(from: 0, to: CGFloat(Double(library.batchDone) / Double(max(library.batchTotal, 1))))
                                        .stroke(theme.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                        .rotationEffect(.degrees(-90))
                                    Image(systemName: "arrow.down")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(theme.c.ink)
                                } else {
                                    Image(systemName: "arrow.down.to.line")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(theme.c.ink)
                                }
                            }
                            .frame(width: 36, height: 36)
                        }
                        .buttonStyle(.plain)
                        .disabled(library.batchActive)

                        Button {
                            if let first = tracks.first { player.play(first, in: tracks) }
                        } label: {
                            Image(systemName: "play.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(theme.c.green))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 8)

                if tracks.isEmpty {
                    EmptyCard(text: "Пока нет избранных треков")
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(tracks) { track in
                            TrackRowView(
                                track: track,
                                isCurrent: player.current?.id == track.id,
                                isPlaying: player.isPlaying && player.current?.id == track.id,
                                isLiked: true,
                                isDisliked: session.isDisliked(track.id),
                                onTap: { player.play(track, in: tracks) }
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 16)
        }
    }
}

// MARK: - Дизлайки

struct DislikesView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerManager

    private var tracks: [Track] {
        if !session.dislikeTracks.isEmpty { return session.dislikeTracks }
        return library.tracks.filter { session.dislikeIDs.contains($0.id) }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Все дизлайки")
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .padding(.top, 8)

                if tracks.isEmpty {
                    EmptyCard(text: "Дизлайков пока нет")
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(tracks) { track in
                            TrackRowView(
                                track: track,
                                isCurrent: player.current?.id == track.id,
                                isPlaying: player.isPlaying && player.current?.id == track.id,
                                isLiked: session.isFavorite(track.id),
                                isDisliked: true,
                                onTap: { player.play(track, in: tracks) },
                                onLike: { Task { await session.toggleFavorite(track.id) } },
                                onDislike: { Task { await session.toggleDislike(track.id) } }
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 16)
        }
    }
}

// MARK: - Все альбомы / все синглы

struct AllAlbumsView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var library: LibraryStore

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Все альбомы")
                    .font(.system(size: 24, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .padding(.top, 8)
                if library.albums.isEmpty {
                    EmptyCard(text: "Пока нет альбомов")
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(library.albums) { album in
                            NavigationLink(value: Route.album(album.id)) {
                                AlbumCardView(album: album)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 16)
        }
    }
}

struct AllSinglesView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var player: PlayerManager
    @State private var playlistTarget: Track?

    var body: some View {
        let singles = library.singles
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Все синглы · \(singles.count)")
                    .font(.system(size: 24, weight: .heavy))
                    .foregroundColor(theme.c.ink)
                    .padding(.top, 8)
                if singles.isEmpty {
                    EmptyCard(text: "Пока нет синглов")
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(singles) { track in
                            TrackRowView(
                                track: track,
                                isCurrent: player.current?.id == track.id,
                                isPlaying: player.isPlaying && player.current?.id == track.id,
                                isLiked: session.isFavorite(track.id),
                                isDisliked: session.isDisliked(track.id),
                                onTap: { player.play(track, in: singles) },
                                onLike: { Task { await session.toggleFavorite(track.id) } },
                                onDislike: { Task { await session.toggleDislike(track.id) } },
                                onAddToPlaylist: { playlistTarget = track }
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 16)
        }
        .sheet(item: $playlistTarget) { track in
            AddToPlaylistView(track: track)
                .environmentObject(theme)
                .environmentObject(session)
                .environmentObject(library)
        }
    }
}

// MARK: - Server host

struct ServerHostHeader: View {
    @EnvironmentObject private var theme: ThemeStore

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(theme.c.green.opacity(0.14))
                    .frame(width: 72, height: 72)
                Image(systemName: "server.rack")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundColor(theme.c.green)
            }
            Text("Server host")
                .font(.system(size: 20, weight: .heavy))
                .foregroundColor(theme.c.ink)
        }
    }
}

// MARK: - Меню аккаунта

struct AccountMenuView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @Binding var path: [Route]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                ServerHostHeader()
                    .padding(.top, 20)
                VStack(spacing: 10) {
                    Button {
                        Task {
                            await session.logout()
                            path.removeAll()
                        }
                    } label: {
                        menuButton("Log Out")
                    }
                    .buttonStyle(.plain)
                    NavigationLink(value: Route.accountSettings) {
                        menuButton("Settings")
                    }
                    .buttonStyle(.plain)
                }
                .padding(14)
                .frame(maxWidth: .infinity)
                .glassCard(radius: 22)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
    }

    private func menuButton(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 16, weight: .heavy))
            .foregroundColor(theme.c.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .glassPill(radius: 24, interactive: true)
    }
}

// MARK: - Настройки аккаунта

struct AccountSettingsView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    @Binding var path: [Route]

    @State private var email = ""
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var currentPassword = ""
    @State private var newPassword = ""
    @State private var confirmPassword = ""
    @State private var profileMessage = ""
    @State private var profileOk = false
    @State private var passMessage = ""
    @State private var passOk = false
    @State private var initialized = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                ServerHostHeader()
                    .padding(.top, 16)

                VStack(spacing: 10) {
                    LabeledField(placeholder: "Email", text: $email, keyboard: .emailAddress)
                    LabeledField(placeholder: "Name", text: $firstName)
                    LabeledField(placeholder: "Subname", text: $lastName)
                    if !profileMessage.isEmpty {
                        Text(profileMessage)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(profileOk ? theme.c.green : Color(red: 0.75, green: 0.18, blue: 0.18))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Button {
                        saveProfile()
                    } label: {
                        actionButton("Save")
                    }
                    .buttonStyle(.plain)
                }
                .padding(14)
                .frame(maxWidth: .infinity)
                .glassCard(radius: 22)

                VStack(spacing: 10) {
                    LabeledField(placeholder: "Current Password", text: $currentPassword, secure: true)
                    LabeledField(placeholder: "New Password", text: $newPassword, secure: true)
                    LabeledField(placeholder: "Confirm Password", text: $confirmPassword, secure: true)
                    if !passMessage.isEmpty {
                        Text(passMessage)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(passOk ? theme.c.green : Color(red: 0.75, green: 0.18, blue: 0.18))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Button {
                        changePassword()
                    } label: {
                        actionButton("Change Password")
                    }
                    .buttonStyle(.plain)
                }
                .padding(14)
                .frame(maxWidth: .infinity)
                .glassCard(radius: 22)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .onAppear {
            if !initialized, let user = session.user {
                initialized = true
                email = user.email
                if let fn = user.firstName, let ln = user.lastName, !fn.isEmpty || !ln.isEmpty {
                    firstName = fn
                    lastName = ln
                } else {
                    let parts = user.name.split(separator: " ")
                    firstName = parts.first.map(String.init) ?? ""
                    lastName = parts.count > 1 ? parts.dropFirst().joined(separator: " ") : ""
                }
            }
        }
    }

    private func actionButton(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 15, weight: .heavy))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(RoundedRectangle(cornerRadius: 23, style: .continuous).fill(theme.c.green))
    }

    private func saveProfile() {
        let e = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let fn = firstName.trimmingCharacters(in: .whitespacesAndNewlines)
        let ln = lastName.trimmingCharacters(in: .whitespacesAndNewlines)
        if e.isEmpty || fn.isEmpty || ln.isEmpty {
            profileOk = false
            profileMessage = "Заполните все поля"
            return
        }
        Task {
            let ok = await session.updateProfile(email: e, firstName: fn, lastName: ln)
            profileOk = ok
            profileMessage = ok ? "Данные сохранены" : (session.errorMessage ?? "Ошибка. Попробуйте ещё раз.")
        }
    }

    private func changePassword() {
        if currentPassword.isEmpty || newPassword.isEmpty || confirmPassword.isEmpty {
            passOk = false
            passMessage = "Заполните все поля"
            return
        }
        if newPassword != confirmPassword {
            passOk = false
            passMessage = "Пароли не совпадают"
            return
        }
        if newPassword.count < 6 {
            passOk = false
            passMessage = "Пароль: минимум 6 символов"
            return
        }
        Task {
            let ok = await session.changePassword(current: currentPassword, new: newPassword)
            passOk = ok
            passMessage = ok ? "Пароль изменён" : (session.errorMessage ?? "Ошибка. Попробуйте ещё раз.")
            if ok {
                currentPassword = ""
                newPassword = ""
                confirmPassword = ""
            }
        }
    }
}

// MARK: - Вход / регистрация

struct AuthView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var session: SessionStore
    let register: Bool
    @Binding var path: [Route]

    @State private var login = ""
    @State private var email = ""
    @State private var password = ""
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var message = ""
    @State private var busy = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                ServerHostHeader()
                    .padding(.top, 20)
                VStack(spacing: 10) {
                    if register {
                        LabeledField(placeholder: "Email*", text: $email, keyboard: .emailAddress)
                        LabeledField(placeholder: "Login*", text: $login)
                        LabeledField(placeholder: "Password*", text: $password, secure: true)
                        LabeledField(placeholder: "Name*", text: $firstName)
                        LabeledField(placeholder: "Subname*", text: $lastName)
                    } else {
                        LabeledField(placeholder: "Login", text: $login)
                        LabeledField(placeholder: "Password", text: $password, secure: true)
                    }
                    if !message.isEmpty {
                        Text(message)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Color(red: 0.75, green: 0.18, blue: 0.18))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Button {
                        submit()
                    } label: {
                        Text(busy ? "…" : (register ? "Register" : "Auth"))
                            .font(.system(size: 16, weight: .heavy))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(theme.c.green))
                    }
                    .buttonStyle(.plain)
                    .disabled(busy)
                }
                .padding(14)
                .frame(maxWidth: .infinity)
                .glassCard(radius: 22)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
    }

    private func submit() {
        let l = login.trimmingCharacters(in: .whitespacesAndNewlines)
        if register {
            let e = email.trimmingCharacters(in: .whitespacesAndNewlines)
            let fn = firstName.trimmingCharacters(in: .whitespacesAndNewlines)
            let ln = lastName.trimmingCharacters(in: .whitespacesAndNewlines)
            if l.isEmpty || e.isEmpty || password.isEmpty || fn.isEmpty || ln.isEmpty {
                message = "Заполните все поля"
                return
            }
            busy = true
            message = ""
            Task {
                let ok = await session.registerOnly(login: l, email: e, password: password, firstName: fn, lastName: ln)
                busy = false
                if ok {
                    session.showToast("Аккаунт создан! Теперь войдите в него.")
                    path.removeLast()
                } else {
                    message = session.errorMessage ?? "Ошибка. Попробуйте ещё раз."
                }
            }
        } else {
            if l.isEmpty || password.isEmpty {
                message = "Заполните все поля"
                return
            }
            busy = true
            message = ""
            Task {
                let ok = await session.login(login: l, password: password)
                busy = false
                if ok {
                    path.removeAll()
                } else {
                    message = session.errorMessage ?? "Ошибка. Попробуйте ещё раз."
                }
            }
        }
    }
}
