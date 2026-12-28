import Foundation

@MainActor
final class LibraryStore: ObservableObject {
    @Published var tracks: [Track] = []
    @Published var albums: [Album] = []
    @Published var artists: [Artist] = []
    @Published var isLoading = false
    @Published var errorText: String?

    private var loaded = false

    var singles: [Track] {
        tracks.filter { $0.albumName == "Single" }
    }

    func load(force: Bool = false) async {
        if isLoading { return }
        if loaded && !force { return }
        isLoading = true
        errorText = nil
        do {
            async let t = APIClient.shared.tracks()
            async let a = APIClient.shared.albums()
            async let ar = APIClient.shared.artists()
            let (tracksRes, albumsRes, artistsRes) = try await (t, a, ar)
            tracks = tracksRes
            albums = albumsRes.sorted { ($0.created_at ?? "") > ($1.created_at ?? "") }
            artists = artistsRes
            loaded = true
        } catch {
            if tracks.isEmpty && albums.isEmpty {
                errorText = "Не удалось загрузить библиотеку"
            }
        }
        isLoading = false
    }

    func track(by id: String) -> Track? {
        tracks.first { $0.id == id }
    }

    func album(by id: String) -> Album? {
        albums.first { $0.id == id }
    }

    func albumCount(for album: Album) -> Int {
        if let c = album.tracks_count { return c }
        return tracks.filter { $0.albumName == album.name }.count
    }

    func albumTracks(_ album: Album) -> [Track] {
        if let list = album.tracks, !list.isEmpty { return list }
        return tracks.filter { $0.albumName == album.name }
    }

    func favoriteTracks(_ ids: Set<String>) -> [Track] {
        tracks.filter { ids.contains($0.id) }
    }

    func orderedTracks(_ ids: [String]) -> [Track] {
        var out: [Track] = []
        var seen = Set<String>()
        for id in ids {
            if seen.contains(id) { continue }
            if let t = track(by: id) {
                out.append(t)
                seen.insert(id)
            }
        }
        return out
    }

    func searchLocal(_ query: String) -> (tracks: [Track], albums: [Album], artists: [Artist]) {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return ([], [], []) }
        let tr = tracks.filter {
            $0.title.lowercased().contains(q)
                || $0.artist.lowercased().contains(q)
                || $0.albumName.lowercased().contains(q)
        }
        let al = albums.filter {
            $0.name.lowercased().contains(q) || (($0.artists ?? "").lowercased().contains(q))
        }
        let ar = artists.filter { $0.name.lowercased().contains(q) }
        return (tr, al, ar)
    }
}
