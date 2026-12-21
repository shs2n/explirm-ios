import Foundation

final class APIClient {
    static let shared = APIClient()
    static let baseURL = "https://m.explir.ru"

    private init() {}

    private func fetchJSON<T: Decodable>(_ path: String, as type: T.Type) async throws -> T {
        guard let url = URL(string: APIClient.baseURL + path) else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 25
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    func fetchTracks() async throws -> [Track] {
        let response = try await fetchJSON("/api/tracks.php?action=list", as: TracksResponse.self)
        return response.tracks ?? []
    }

    func fetchAlbums() async throws -> [Album] {
        let response = try await fetchJSON("/api/albums.php?action=list", as: AlbumsResponse.self)
        return response.albums ?? []
    }

    static func streamURL(for track: Track) -> URL? {
        let encoded = track.id.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? track.id
        return URL(string: baseURL + "/api/stream.php?id=" + encoded)
    }

    static func coverURL(_ cover: String?) -> URL? {
        guard let raw = cover?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        if raw.lowercased().hasPrefix("http") { return URL(string: raw) }
        if raw.hasPrefix("/") { return URL(string: baseURL + raw) }
        return URL(string: baseURL + "/app/" + raw)
    }
}
