import Foundation
import Combine

// MARK: - Скачанные треки

struct DownloadedTrack: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let artist: String
    let taq: String?
    let duration: Double
    let cover: String?
    let fileName: String
    let size: Int64
}

enum DownloadStorage {
    static func directory() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("ExplirMDownloads", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func fileURL(id: String) -> URL { directory().appendingPathComponent(id + ".mp3") }

    static func existingURL(id: String) -> URL? {
        let f = fileURL(id: id)
        return FileManager.default.fileExists(atPath: f.path) ? f : nil
    }

    static func fileSize(id: String) -> Int64 {
        let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL(id: id).path)
        return (attrs?[.size] as? NSNumber)?.int64Value ?? 0
    }
}

extension Notification.Name {
    static let explorirDownloadsChanged = Notification.Name("explirm_downloads_changed")
    static let presentAddToPlaylist = Notification.Name("explirm_present_add_to_playlist")
}

@MainActor
final class LibraryStore: ObservableObject {
    @Published var tracks: [Track] = []
    @Published var albums: [Album] = []
    @Published var artists: [Artist] = []
    @Published var downloads: [DownloadedTrack] = []
    @Published var isLoading = false
    @Published var errorText: String?

    // Пакетное скачивание (для «Скачать все» в избранном)
    @Published var batchActive = false
    @Published var batchTotal = 0
    @Published var batchDone = 0
    @Published var batchFailed = 0
    @Published var batchCurrentTitle = ""

    private var loaded = false
    private let downloadsKey = "explirm_downloads"

    init() {
        if let data = UserDefaults.standard.data(forKey: downloadsKey),
           let list = try? JSONDecoder().decode([DownloadedTrack].self, from: data) {
            downloads = list
        }
    }

    var singles: [Track] { tracks.filter { $0.albumName == "Single" } }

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
            notifyNovelty(tracksRes, albumsRes)
        } catch {
            if tracks.isEmpty && albums.isEmpty { errorText = "Не удалось загрузить библиотеку" }
        }
        isLoading = false
    }

    private func notifyNovelty(_ newTracks: [Track], _ newAlbums: [Album]) {
        let d = UserDefaults.standard
        let tracksKey = "explir_seen_track_ids"
        let albumsKey = "explir_seen_album_ids"
        if let old = d.stringArray(forKey: tracksKey), !old.isEmpty {
            let known = Set(old)
            let added = newTracks.filter { !known.contains($0.id) }
            if !added.isEmpty {
                ExplirNotify.newTracks(count: added.count, names: added.prefix(3).map { $0.title })
            }
        }
        d.set(newTracks.map { $0.id }, forKey: tracksKey)
        if let old = d.stringArray(forKey: albumsKey), !old.isEmpty {
            let known = Set(old)
            let added = newAlbums.filter { !known.contains($0.id) }
            if !added.isEmpty {
                ExplirNotify.newAlbums(count: added.count, names: added.prefix(3).map { $0.name })
            }
        }
        d.set(newAlbums.map { $0.id }, forKey: albumsKey)
    }

    func track(by id: String) -> Track? { tracks.first { $0.id == id } }
    func album(by id: String) -> Album? { albums.first { $0.id == id } }

    func albumCount(for album: Album) -> Int {
        if let c = album.tracks_count { return c }
        return tracks.filter { $0.albumName == album.name }.count
    }

    func albumTracks(_ album: Album) -> [Track] {
        if let list = album.tracks, !list.isEmpty { return list }
        return tracks.filter { $0.albumName == album.name }
    }

    func orderedTracks(_ ids: [String]) -> [Track] {
        var out: [Track] = []
        var seen = Set<String>()
        for id in ids where !seen.contains(id) {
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
            $0.title.lowercased().contains(q) || $0.artist.lowercased().contains(q) || $0.albumName.lowercased().contains(q)
        }
        let al = albums.filter { $0.name.lowercased().contains(q) || (($0.artists ?? "").lowercased().contains(q)) }
        let ar = artists.filter { $0.name.lowercased().contains(q) }
        return (tr, al, ar)
    }

    // MARK: Скачанные треки

    private func saveDownloads() {
        if let data = try? JSONEncoder().encode(downloads) {
            UserDefaults.standard.set(data, forKey: downloadsKey)
        }
    }

    func isDownloaded(_ id: String) -> Bool { downloads.contains { $0.id == id } }

    @discardableResult
    func download(_ track: Track) async -> Bool {
        if isDownloaded(track.id), DownloadStorage.existingURL(id: track.id) != nil { return true }
        guard let url = APIClient.streamURL(for: track) else { return false }
        do {
            let (tmp, resp) = try await URLSession.shared.download(from: url)
            guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else { return false }
            let dst = DownloadStorage.fileURL(id: track.id)
            try? FileManager.default.removeItem(at: dst)
            try FileManager.default.moveItem(at: tmp, to: dst)
            let size = DownloadStorage.fileSize(id: track.id)
            let item = DownloadedTrack(
                id: track.id, title: track.title, artist: track.artist, taq: track.taq,
                duration: track.durationValue, cover: track.cover,
                fileName: track.id + ".mp3", size: size
            )
            downloads.removeAll { $0.id == track.id }
            downloads.insert(item, at: 0)
            saveDownloads()
            NotificationCenter.default.post(name: .explorirDownloadsChanged, object: nil)
            ActionLog.log("Трек скачан", category: "library", details: [
                "id": track.id,
                "title": track.title,
                "artist": track.artist,
                "bytes": "\(size)",
                "fileName": item.fileName
            ])
            if !batchActive {
                ExplirNotify.trackDownloaded(title: track.title, id: track.id, size: size)
            }
            return true
        } catch {
            ActionLog.log("Ошибка скачивания трека", category: "library", level: "error", details: [
                "id": track.id,
                "title": track.title,
                "error": error.localizedDescription
            ])
            return false
        }
    }

    func startBatchDownload(_ list: [Track]) {
        guard !batchActive else { return }
        let targets = list.filter { $0.blocked != true }
        batchTotal = targets.count
        batchDone = 0
        batchFailed = 0
        batchCurrentTitle = ""
        if targets.isEmpty { return }
        batchActive = true
        Task { [weak self] in
            guard let self = self else { return }
            for t in targets {
                self.batchCurrentTitle = t.title
                let ok = await self.download(t)
                if ok { self.batchDone += 1 } else { self.batchFailed += 1; self.batchDone += 1 }
            }
            let done = self.batchDone - self.batchFailed
            ExplirNotify.downloadsBatchFinished(count: done, failed: self.batchFailed)
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            self.batchActive = false
            self.batchCurrentTitle = ""
        }
    }

    func removeDownload(_ id: String) {
        try? FileManager.default.removeItem(at: DownloadStorage.fileURL(id: id))
        downloads.removeAll { $0.id == id }
        saveDownloads()
        NotificationCenter.default.post(name: .explorirDownloadsChanged, object: nil)
        ActionLog.log("Скачанный трек удалён", category: "library", details: ["id": id])
    }

    func removeAllDownloads() {
        let dir = DownloadStorage.directory()
        if let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
            for f in files { try? FileManager.default.removeItem(at: f) }
        }
        downloads = []
        saveDownloads()
        NotificationCenter.default.post(name: .explorirDownloadsChanged, object: nil)
    }

    var downloadsBytes: Int64 {
        downloads.reduce(Int64(0)) { $0 + $1.size }
    }

    func storageInfo() -> (total: Int64, free: Int64) {
        let attrs = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory())
        let total = (attrs?[.systemSize] as? NSNumber)?.int64Value ?? 0
        let free = (attrs?[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
        return (total, free)
    }

    func memoryStats() -> (phone: Int64, music: Int64, interface: Int64, files: Int, total: Int64, free: Int64) {
        var iface: Int64 = Int64(URLCache.shared.currentDiskUsage)
        var files = 0
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
        if let caches = caches,
           let enumerator = FileManager.default.enumerator(at: caches, includingPropertiesForKeys: [.fileSizeKey]) {
            for case let file as URL in enumerator {
                if let values = try? file.resourceValues(forKeys: [.fileSizeKey]), let size = values.fileSize {
                    iface += Int64(size)
                    files += 1
                }
            }
        }
        let music = downloadsBytes
        let st = storageInfo()
        let usedTotal = max(0, st.total - st.free)
        let phone = max(0, usedTotal - music - iface)
        return (phone, music, iface, files, st.total, st.free)
    }

    func resetLibrary() {
        removeAllDownloads()
        URLCache.shared.removeAllCachedResponses()
        tracks = []
        albums = []
        artists = []
        loaded = false
    }
}
