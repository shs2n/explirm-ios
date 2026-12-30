import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case server(String)
    case network(String)
    case decoding

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Некорректный адрес"
        case .server(let msg): return msg
        case .network(let msg): return msg
        case .decoding: return "Некорректный ответ сервера"
        }
    }
}

protocol APIResponse {
    var ok: Bool? { get }
    var error: String? { get }
}

private struct ErrorBody: Codable {
    let ok: Bool?
    let error: String?
}

final class APIClient {
    static let shared = APIClient()
    static let baseURL = "https://m.explir.ru"

    var token: String?

    private init() {}

    // MARK: - Ядро запросов

    private func request<T: Decodable>(
        _ endpoint: String,
        query: [URLQueryItem] = [],
        method: String = "GET",
        body: [String: Any]? = nil
    ) async throws -> T {
        var comps = URLComponents(string: APIClient.baseURL + endpoint)
        if !query.isEmpty { comps?.queryItems = query }
        guard let url = comps?.url else { throw APIError.invalidURL }

        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 30
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token = token, !token.isEmpty {
            req.setValue(token, forHTTPHeaderField: "X-Auth-Token")
        }
        if let body = body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }

        let startedAt = Date()
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: req)
        } catch {
            ActionLog.log("Сетевая ошибка", category: "network", level: "error", details: [
                "method": method,
                "endpoint": endpoint,
                "error": error.localizedDescription
            ])
            throw APIError.network("Нет соединения с сервером")
        }

        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let elapsedMs = Int(Date().timeIntervalSince(startedAt) * 1000)
        if !(200...299).contains(status) {
            var serverMessage = ""
            if let errBody = try? JSONDecoder().decode(ErrorBody.self, from: data),
               let msg = errBody.error, !msg.isEmpty {
                serverMessage = msg
            }
            ActionLog.log("HTTP ошибка", category: "network", level: "error", details: [
                "method": method,
                "endpoint": endpoint,
                "status": "\(status)",
                "ms": "\(elapsedMs)",
                "error": serverMessage
            ])
            if !serverMessage.isEmpty {
                throw APIError.server(serverMessage)
            }
            throw APIError.server("Ошибка сервера (\(status))")
        }

        let decoded: T
        do {
            decoded = try JSONDecoder().decode(T.self, from: data)
        } catch {
            ActionLog.log("Ошибка декодирования ответа", category: "network", level: "error", details: [
                "endpoint": endpoint,
                "status": "\(status)",
                "error": error.localizedDescription
            ])
            throw APIError.decoding
        }
        if let r = decoded as? APIResponse, r.ok == false {
            let msg = r.error ?? "Ошибка запроса"
            ActionLog.log("API вернул ошибку", category: "network", level: "error", details: [
                "endpoint": endpoint,
                "status": "\(status)",
                "error": msg
            ])
            throw APIError.server(msg)
        }
        ActionLog.log("API запрос выполнен", category: "network", level: "debug", details: [
            "method": method,
            "endpoint": endpoint,
            "status": "\(status)",
            "bytes": "\(data.count)",
            "ms": "\(elapsedMs)"
        ])
        return decoded
    }

    // MARK: - Каталог

    func tracks() async throws -> [Track] {
        let r: TracksResponse = try await request("/api/tracks.php", query: [URLQueryItem(name: "action", value: "list")])
        return r.tracks ?? []
    }

    func tracksPage(offset: Int, limit: Int = 50) async throws -> [Track] {
        let r: TracksResponse = try await request("/api/tracks.php", query: [
            URLQueryItem(name: "action", value: "page"),
            URLQueryItem(name: "offset", value: "\(offset)"),
            URLQueryItem(name: "limit", value: "\(limit)")
        ])
        return r.tracks ?? []
    }

    func searchTracks(q: String, tag: String = "", offset: Int = 0, limit: Int = 50) async throws -> [Track] {
        var items: [URLQueryItem] = [
            URLQueryItem(name: "action", value: "search"),
            URLQueryItem(name: "q", value: q),
            URLQueryItem(name: "offset", value: "\(offset)"),
            URLQueryItem(name: "limit", value: "\(limit)")
        ]
        if !tag.isEmpty { items.append(URLQueryItem(name: "tag", value: tag)) }
        let r: TracksResponse = try await request("/api/tracks.php", query: items)
        return r.tracks ?? []
    }

    func track(id: String) async throws -> Track {
        let r: TrackResponse = try await request("/api/tracks.php", query: [
            URLQueryItem(name: "action", value: "one"),
            URLQueryItem(name: "id", value: id)
        ])
        guard let track = r.track else { throw APIError.server("Трек не найден") }
        return track
    }

    func albums() async throws -> [Album] {
        let r: AlbumsResponse = try await request("/api/albums.php", query: [URLQueryItem(name: "action", value: "list")])
        return r.albums ?? []
    }

    func album(id: String) async throws -> Album {
        let r: AlbumResponse = try await request("/api/albums.php", query: [
            URLQueryItem(name: "action", value: "one"),
            URLQueryItem(name: "id", value: id)
        ])
        guard let album = r.album else { throw APIError.server("Альбом не найден") }
        return album
    }

    func artists() async throws -> [Artist] {
        let r: ArtistsResponse = try await request("/api/artists.php", query: [URLQueryItem(name: "action", value: "list")])
        return r.artists ?? []
    }

    func artist(id: String) async throws -> ArtistResponse {
        try await request("/api/artists.php", query: [
            URLQueryItem(name: "action", value: "one"),
            URLQueryItem(name: "id", value: id)
        ])
    }

    // MARK: - Авторизация и аккаунт

    func register(login: String, email: String, password: String, firstName: String, lastName: String) async throws -> RegisterResponse {
        try await request("/api/auth.php", query: [URLQueryItem(name: "action", value: "register")], method: "POST", body: [
            "login": login,
            "email": email,
            "password": password,
            "firstName": firstName,
            "lastName": lastName
        ])
    }

    func login(login: String, password: String) async throws -> LoginResponse {
        try await request("/api/auth.php", query: [URLQueryItem(name: "action", value: "login")], method: "POST", body: [
            "login": login,
            "password": password
        ])
    }

    func logout() async throws -> SimpleResponse {
        try await request("/api/auth.php", query: [URLQueryItem(name: "action", value: "logout")], method: "POST", body: [:])
    }

    func accountProfile() async throws -> User {
        let r: MeResponse = try await request("/api/account.php", query: [URLQueryItem(name: "action", value: "profile")])
        guard let user = r.user else { throw APIError.server("Профиль недоступен") }
        return user
    }

    func accountUpdate(email: String, firstName: String, lastName: String) async throws -> User {
        let r: MeResponse = try await request("/api/account.php", query: [URLQueryItem(name: "action", value: "update")], method: "POST", body: [
            "email": email,
            "firstName": firstName,
            "lastName": lastName
        ])
        guard let user = r.user else { throw APIError.server("Профиль не обновлён") }
        return user
    }

    func accountPassword(current: String, new: String) async throws -> SimpleResponse {
        try await request("/api/account.php", query: [URLQueryItem(name: "action", value: "password")], method: "POST", body: [
            "currentPassword": current,
            "newPassword": new
        ])
    }

    // MARK: - Избранное

    func favorites() async throws -> [Track] {
        let r: TracksResponse = try await request("/api/favorites.php", query: [URLQueryItem(name: "action", value: "list")])
        return r.tracks ?? []
    }

    func favoriteAdd(_ trackId: String) async throws -> SimpleResponse {
        try await request("/api/favorites.php", query: [URLQueryItem(name: "action", value: "add")], method: "POST", body: ["trackId": trackId])
    }

    func favoriteRemove(_ trackId: String) async throws -> SimpleResponse {
        try await request("/api/favorites.php", query: [URLQueryItem(name: "action", value: "remove")], method: "POST", body: ["trackId": trackId])
    }

    // MARK: - Дизлайки

    func dislikes() async throws -> [Track] {
        let r: TracksResponse = try await request("/api/dislikes.php", query: [URLQueryItem(name: "action", value: "list")])
        return r.tracks ?? []
    }

    func dislikeAdd(_ trackId: String) async throws -> SimpleResponse {
        try await request("/api/dislikes.php", query: [URLQueryItem(name: "action", value: "add")], method: "POST", body: ["trackId": trackId])
    }

    func dislikeRemove(_ trackId: String) async throws -> SimpleResponse {
        try await request("/api/dislikes.php", query: [URLQueryItem(name: "action", value: "remove")], method: "POST", body: ["trackId": trackId])
    }

    // MARK: - Плейлисты

    func playlists() async throws -> [Playlist] {
        let r: PlaylistsResponse = try await request("/api/playlists.php", query: [URLQueryItem(name: "action", value: "list")])
        return r.playlists ?? []
    }

    func playlistCreate(name: String) async throws -> PlaylistCreatedResponse {
        try await request("/api/playlists.php", query: [URLQueryItem(name: "action", value: "create")], method: "POST", body: ["name": name])
    }

    func playlistAdd(playlistId: Int, trackId: String) async throws -> SimpleResponse {
        try await request("/api/playlists.php", query: [URLQueryItem(name: "action", value: "add")], method: "POST", body: [
            "playlistId": playlistId,
            "trackId": trackId
        ])
    }

    func playlistRemove(playlistId: Int, trackId: String) async throws -> SimpleResponse {
        try await request("/api/playlists.php", query: [URLQueryItem(name: "action", value: "remove")], method: "POST", body: [
            "playlistId": playlistId,
            "trackId": trackId
        ])
    }

    func playlistRename(playlistId: Int, name: String) async throws -> SimpleResponse {
        try await request("/api/playlists.php", query: [URLQueryItem(name: "action", value: "rename")], method: "POST", body: [
            "playlistId": playlistId,
            "name": name
        ])
    }

    func playlistDelete(playlistId: Int) async throws -> SimpleResponse {
        try await request("/api/playlists.php", query: [URLQueryItem(name: "action", value: "delete")], method: "POST", body: [
            "playlistId": playlistId
        ])
    }

    // MARK: - История

    func history() async throws -> [Track] {
        let r: TracksResponse = try await request("/api/history.php", query: [URLQueryItem(name: "action", value: "list")])
        return r.tracks ?? []
    }

    func historyAdd(_ trackId: String) async throws -> SimpleResponse {
        try await request("/api/history.php", query: [URLQueryItem(name: "action", value: "add")], method: "POST", body: ["trackId": trackId])
    }

    // MARK: - URL-хелперы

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

    static func lyricsURL(for id: String) -> URL? {
        let enc = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        return URL(string: baseURL + "/app/text/" + enc + ".txt")
    }

    static func swiftedDataURL(release: String) -> URL? {
        let enc = release.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? release
        return URL(string: baseURL + "/app/ExplirM-library/swifted" + enc + ".data")
    }

    func checkClientUpdate() async -> UpdateCheck {
        let encoded = AppInfo.version.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        guard let url = URL(string: APIClient.baseURL + "/api/emu.php?action=check&platform=swift&version=\(encoded)") else {
            return UpdateCheck(hasUpdate: false, current: AppInfo.version, info: nil)
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return UpdateCheck(hasUpdate: false, current: AppInfo.version, info: nil)
            }
            let has = obj["has_update"] as? Bool ?? false
            let current = obj["current"] as? String ?? AppInfo.version
            guard let upd = obj["update"] as? [String: Any] else {
                return UpdateCheck(hasUpdate: false, current: current, info: nil)
            }
            let release = (upd["release"] as? String) ?? (upd["version"] as? String) ?? ""
            var ver = release
            var pkg = ""
            if let p = release.firstIndex(of: "("), release.hasSuffix(")") {
                ver = String(release[..<p])
                pkg = String(release[release.index(after: p)..<release.index(before: release.endIndex)])
            }
            let transfer = (upd["vector_ios_comparation"] as? String) ?? ""
            let ipa = (upd["ipa_link"] as? String) ?? ""
            let tf = (upd["testflight"] as? String) ?? ""
            let changelog = (upd["changelog"] as? String) ?? ""
            let info = UpdateInfo(version: ver, package: pkg, transfer: transfer, release: release, ipaURL: ipa, testflight: tf, changelog: changelog)
            return UpdateCheck(hasUpdate: has && !release.isEmpty, current: current, info: info)
        } catch {
            return UpdateCheck(hasUpdate: false, current: AppInfo.version, info: nil)
        }
    }
}

struct UpdateInfo: Hashable {
    let version: String
    let package: String
    let transfer: String
    let release: String
    let ipaURL: String
    let testflight: String
    let changelog: String
}

struct UpdateCheck {
    let hasUpdate: Bool
    let current: String
    let info: UpdateInfo?
}

// MARK: - Ответы API

struct TracksResponse: Codable, APIResponse {
    let ok: Bool?
    let error: String?
    let tracks: [Track]?
}

struct TrackResponse: Codable, APIResponse {
    let ok: Bool?
    let error: String?
    let track: Track?
}

struct AlbumsResponse: Codable, APIResponse {
    let ok: Bool?
    let error: String?
    let albums: [Album]?
}

struct AlbumResponse: Codable, APIResponse {
    let ok: Bool?
    let error: String?
    let album: Album?
}

struct ArtistsResponse: Codable, APIResponse {
    let ok: Bool?
    let error: String?
    let artists: [Artist]?
}

struct ArtistResponse: Codable, APIResponse {
    let ok: Bool?
    let error: String?
    let artist: Artist?
    let tracks: [Track]?
    let albums: [Album]?
}

struct LoginResponse: Codable, APIResponse {
    let ok: Bool?
    let error: String?
    let token: String?
    let user: User?
}

struct RegisterResponse: Codable, APIResponse {
    let ok: Bool?
    let error: String?
    let userId: String?
    let login: String?
    let name: String?
}

struct MeResponse: Codable, APIResponse {
    let ok: Bool?
    let error: String?
    let user: User?
}

struct PlaylistsResponse: Codable, APIResponse {
    let ok: Bool?
    let error: String?
    let playlists: [Playlist]?
}

struct PlaylistCreatedResponse: Codable, APIResponse {
    let ok: Bool?
    let error: String?
    let id: Int?
    let name: String?
}

struct SimpleResponse: Codable, APIResponse {
    let ok: Bool?
    let error: String?
    let updated: Bool?
    let added: Bool?
    let removed: Bool?
}
