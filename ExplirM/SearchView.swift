import SwiftUI
import UIKit

struct SearchView: View {
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var player: PlayerManager
    @Binding var path: [Route]

    @State private var query = ""
    @State private var serverTracks: [Track]?
    @State private var searching = false
    @State private var searchTask: Task<Void, Never>?
    @State private var history: [String] = []
    @State private var playlistTarget: Track?
    @FocusState private var focused: Bool

    private let historyKey = "explirm_search_history"

    var body: some View {
        VStack(spacing: 10) {
            searchBar
                .padding(.horizontal, 14)
                .padding(.top, 8)

            if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                initialContent
            } else {
                resultsContent
            }
        }
        .onAppear {
            history = UserDefaults.standard.stringArray(forKey: historyKey) ?? []
        }
        .onChange(of: query) { newValue in
            scheduleSearch(newValue)
        }
        .sheet(item: $playlistTarget) { track in
            AddToPlaylistView(track: track)
                .environmentObject(theme)
                .environmentObject(session)
                .environmentObject(library)
        }
    }

    // MARK: - Поисковая строка

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(theme.c.muted)
            TextField("Поиск...", text: $query)
                .focused($focused)
                .submitLabel(.search)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(theme.c.ink)
                .onSubmit {
                    runSearchNow(query)
                }
            if !query.isEmpty {
                Button {
                    query = ""
                    serverTracks = nil
                    searching = false
                    searchTask?.cancel()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(theme.c.muted)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 48)
        .glassPill(radius: 24)
    }

    // MARK: - Логика поиска

    private func scheduleSearch(_ value: String) {
        searchTask?.cancel()
        let q = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty {
            serverTracks = nil
            searching = false
            return
        }
        searching = true
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            if Task.isCancelled { return }
            do {
                let tracks = try await APIClient.shared.searchTracks(q: q)
                if Task.isCancelled { return }
                await MainActor.run {
                    if self.query.trimmingCharacters(in: .whitespacesAndNewlines) == q {
                        self.serverTracks = tracks
                        self.searching = false
                    }
                }
            } catch {
                await MainActor.run {
                    if self.query.trimmingCharacters(in: .whitespacesAndNewlines) == q {
                        self.serverTracks = nil
                        self.searching = false
                    }
                }
            }
        }
    }

    private func runSearchNow(_ value: String) {
        let q = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        addHistory(q)
        searchTask?.cancel()
        searching = true
        searchTask = Task {
            do {
                let tracks = try await APIClient.shared.searchTracks(q: q)
                await MainActor.run {
                    self.serverTracks = tracks
                    self.searching = false
                }
            } catch {
                await MainActor.run {
                    self.serverTracks = nil
                    self.searching = false
                }
            }
        }
    }

    private func addHistory(_ q: String) {
        var h = history
        h.removeAll { $0.caseInsensitiveCompare(q) == .orderedSame }
        h.insert(q, at: 0)
        if h.count > 12 { h = Array(h.prefix(12)) }
        history = h
        UserDefaults.standard.set(h, forKey: historyKey)
    }

    // MARK: - Начальный экран

    private var initialContent: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                if !library.albums.isEmpty {
                    Text("Новые добавленные альбомы:")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(Array(library.albums.prefix(8))) { album in
                                NavigationLink(value: Route.album(album.id)) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        CoverView(url: APIClient.coverURL(album.cover_url), size: 120, radius: 16)
                                        Text(album.name)
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundColor(theme.c.ink)
                                            .lineLimit(1)
                                        Text(album.artists?.isEmpty == false ? album.artists! : "Исполнитель")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(theme.c.muted)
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

                if !library.artists.isEmpty {
                    Text("В ролях исполнители:")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(Array(library.artists.prefix(6))) { artist in
                            NavigationLink(value: Route.artist(artist.id)) {
                                HStack(spacing: 10) {
                                    CoverView(url: APIClient.coverURL(artist.photo), size: 48, radius: 24)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(artist.name)
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundColor(theme.c.ink)
                                            .lineLimit(1)
                                        if let c = artist.tracks_count {
                                            Text("Треков: \(c)")
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundColor(theme.c.muted)
                                        }
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .glassCard(radius: 16)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if !history.isEmpty {
                    HStack {
                        Text("Вы искали:")
                            .font(.system(size: 15, weight: .heavy))
                            .foregroundColor(theme.c.ink)
                        Spacer()
                        Button("Очистить") {
                            history = []
                            UserDefaults.standard.removeObject(forKey: historyKey)
                        }
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(theme.c.blue)
                        .buttonStyle(.plain)
                    }
                    VStack(spacing: 8) {
                        ForEach(history, id: \.self) { item in
                            Button {
                                query = item
                                runSearchNow(item)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "clock.arrow.circlepath")
                                        .foregroundColor(theme.c.muted)
                                    Text(item)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(theme.c.ink)
                                        .lineLimit(1)
                                    Spacer()
                                    Image(systemName: "arrow.up.left")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(theme.c.muted)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .glassCard(radius: 14)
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

    // MARK: - Результаты

    private var resultsContent: some View {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let local = library.searchLocal(q)
        let tracksShown = serverTracks ?? local.tracks
        let albumsShown = local.albums
        let artistsShown = local.artists
        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                if searching && tracksShown.isEmpty {
                    LoadingCard(text: "Поиск…")
                }
                if !tracksShown.isEmpty {
                    Text("Треки")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                    LazyVStack(spacing: 8) {
                        ForEach(tracksShown) { track in
                            TrackRowView(
                                track: track,
                                isCurrent: player.current?.id == track.id,
                                isPlaying: player.isPlaying && player.current?.id == track.id,
                                isLiked: session.isFavorite(track.id),
                                isDisliked: session.isDisliked(track.id),
                                onTap: { player.play(track, in: tracksShown) },
                                onLike: { Task { await session.toggleFavorite(track.id) } },
                                onDislike: { Task { await session.toggleDislike(track.id) } },
                                onAddToPlaylist: { playlistTarget = track }
                            )
                        }
                    }
                }
                if !albumsShown.isEmpty {
                    Text("Альбомы")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                        .padding(.top, 4)
                    LazyVStack(spacing: 8) {
                        ForEach(albumsShown) { album in
                            NavigationLink(value: Route.album(album.id)) {
                                AlbumCardView(album: album)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if !artistsShown.isEmpty {
                    Text("Исполнители")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundColor(theme.c.ink)
                        .padding(.top, 4)
                    LazyVStack(spacing: 8) {
                        ForEach(artistsShown) { artist in
                            NavigationLink(value: Route.artist(artist.id)) {
                                HStack(spacing: 10) {
                                    CoverView(url: APIClient.coverURL(artist.photo), size: 46, radius: 23)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(artist.name)
                                            .font(.system(size: 15, weight: .bold))
                                            .foregroundColor(theme.c.ink)
                                            .lineLimit(1)
                                        if let c = artist.tracks_count {
                                            Text("Треков: \(c)")
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundColor(theme.c.muted)
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(theme.c.muted)
                                }
                                .padding(10)
                                .glassCard(radius: 16)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if tracksShown.isEmpty && albumsShown.isEmpty && artistsShown.isEmpty && !searching {
                    VStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundColor(theme.c.muted)
                        Text("Извините, мы не нашли подходящий по названию альбом или трек.")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(theme.c.muted)
                            .multilineTextAlignment(.center)
                        HStack(spacing: 4) {
                            Text("Если знаете источник или у вас есть эта песня — её можно")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(theme.c.muted)
                            Button("дропнуть") {
                                if let url = URL(string: "https://t.me/em_conductionBot") {
                                    UIApplication.shared.open(url)
                                }
                            }
                            .font(.system(size: 13, weight: .heavy))
                            .foregroundColor(theme.c.blue)
                            .buttonStyle(.plain)
                            Text("через EMBOT!")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(theme.c.muted)
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity)
                    .glassCard(radius: 18)
                    .padding(.top, 10)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 16)
        }
    }
}
