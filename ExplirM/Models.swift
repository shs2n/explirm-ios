import Foundation

// MARK: - Трек

struct Track: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let artist: String
    let taq: String?
    let album: String?
    let duration: Double?
    let genres: [String]?
    let cover: String?
    let streamUrl: String?
    let blocked: Bool?
    let blockReason: String?

    enum CodingKeys: String, CodingKey {
        case id, title, artist, taq, album, duration, genres
        case cover
        case coverUrl = "cover_url"
        case streamUrl
        case streamUrlSnake = "stream_url"
        case blocked, blockReason
    }

    init(id: String, title: String, artist: String, taq: String? = nil, album: String? = nil,
         duration: Double? = nil, genres: [String]? = nil, cover: String? = nil,
         streamUrl: String? = nil, blocked: Bool? = nil, blockReason: String? = nil) {
        self.id = id
        self.title = title
        self.artist = artist
        self.taq = taq
        self.album = album
        self.duration = duration
        self.genres = genres
        self.cover = cover
        self.streamUrl = streamUrl
        self.blocked = blocked
        self.blockReason = blockReason
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? ""
        title = (try? c.decode(String.self, forKey: .title)) ?? "Unknown"
        artist = (try? c.decode(String.self, forKey: .artist)) ?? "Unknown"
        taq = try? c.decodeIfPresent(String.self, forKey: .taq)
        album = try? c.decodeIfPresent(String.self, forKey: .album)
        duration = (try? c.decodeIfPresent(Double.self, forKey: .duration)) ?? nil
        genres = try? c.decodeIfPresent([String].self, forKey: .genres)
        let coverA = try? c.decodeIfPresent(String.self, forKey: .cover)
        let coverB = try? c.decodeIfPresent(String.self, forKey: .coverUrl)
        cover = coverA ?? coverB
        let suA = try? c.decodeIfPresent(String.self, forKey: .streamUrl)
        let suB = try? c.decodeIfPresent(String.self, forKey: .streamUrlSnake)
        streamUrl = suA ?? suB
        blocked = try? c.decodeIfPresent(Bool.self, forKey: .blocked)
        blockReason = try? c.decodeIfPresent(String.self, forKey: .blockReason)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(artist, forKey: .artist)
        try c.encodeIfPresent(taq, forKey: .taq)
        try c.encodeIfPresent(album, forKey: .album)
        try c.encodeIfPresent(duration, forKey: .duration)
        try c.encodeIfPresent(genres, forKey: .genres)
        try c.encodeIfPresent(cover, forKey: .cover)
        try c.encodeIfPresent(streamUrl, forKey: .streamUrl)
        try c.encodeIfPresent(blocked, forKey: .blocked)
        try c.encodeIfPresent(blockReason, forKey: .blockReason)
    }

    var durationValue: Double { duration ?? 0 }

    var albumName: String {
        if let album = album, !album.isEmpty { return album }
        return "Single"
    }
}

// MARK: - Альбом

struct Album: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let artists: String?
    let cover_url: String?
    let created_at: String?
    let tracks_count: Int?
    let tracks: [Track]?

    enum CodingKeys: String, CodingKey {
        case id, name, artists, cover_url, cover, created_at, tracks_count, tracks
    }

    init(id: String, name: String, artists: String? = nil, cover_url: String? = nil,
         created_at: String? = nil, tracks_count: Int? = nil, tracks: [Track]? = nil) {
        self.id = id
        self.name = name
        self.artists = artists
        self.cover_url = cover_url
        self.created_at = created_at
        self.tracks_count = tracks_count
        self.tracks = tracks
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? ""
        name = (try? c.decode(String.self, forKey: .name)) ?? ""
        if let s = try? c.decodeIfPresent(String.self, forKey: .artists) {
            artists = s
        } else if let arr = try? c.decodeIfPresent([String].self, forKey: .artists) {
            artists = arr.joined(separator: ", ")
        } else {
            artists = nil
        }
        let cu = try? c.decodeIfPresent(String.self, forKey: .cover_url)
        let co = try? c.decodeIfPresent(String.self, forKey: .cover)
        cover_url = cu ?? co ?? nil
        created_at = try? c.decodeIfPresent(String.self, forKey: .created_at)
        tracks_count = try? c.decodeIfPresent(Int.self, forKey: .tracks_count)
        tracks = try? c.decodeIfPresent([Track].self, forKey: .tracks)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encodeIfPresent(artists, forKey: .artists)
        try c.encodeIfPresent(cover_url, forKey: .cover_url)
        try c.encodeIfPresent(created_at, forKey: .created_at)
        try c.encodeIfPresent(tracks_count, forKey: .tracks_count)
        try c.encodeIfPresent(tracks, forKey: .tracks)
    }
}

// MARK: - Артист

struct Artist: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let photo: String?
    let tracks_count: Int?

    enum CodingKeys: String, CodingKey {
        case id, name, photo, tracks_count
    }

    init(id: String, name: String, photo: String? = nil, tracks_count: Int? = nil) {
        self.id = id
        self.name = name
        self.photo = photo
        self.tracks_count = tracks_count
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? ""
        name = (try? c.decode(String.self, forKey: .name)) ?? ""
        photo = try? c.decodeIfPresent(String.self, forKey: .photo)
        tracks_count = try? c.decodeIfPresent(Int.self, forKey: .tracks_count)
    }
}

// MARK: - Плейлист

struct Playlist: Identifiable, Codable, Hashable {
    let id: Int
    let name: String
    let items: [String]?

    init(id: Int, name: String, items: [String]? = []) {
        self.id = id
        self.name = name
        self.items = items
    }

    var trackIDs: [String] { items ?? [] }
}

// MARK: - Пользователь

struct User: Codable, Equatable {
    let id: String
    let login: String
    let name: String
    let email: String
    let firstName: String?
    let lastName: String?
}

// MARK: - TAQ

enum TAQTag: String, CaseIterable {
    case ac
    case warn
    case r
    case clear
    case e

    static func normalize(_ raw: String?) -> TAQTag? {
        guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else { return nil }
        return TAQTag(rawValue: value)
    }

    var label: String {
        switch self {
        case .ac: return "AC"
        case .warn: return "!"
        case .r: return "R"
        case .clear: return "CL"
        case .e: return "E"
        }
    }

    var name: String {
        switch self {
        case .ac: return "Анти-ценз"
        case .warn: return "Трек под угрозой исправления"
        case .r: return "Трек с ценз-версии исправится на Анти-ценз"
        case .clear: return "Чистый трек"
        case .e: return "18+"
        }
    }

    var symbol: String {
        switch self {
        case .ac: return "🄰"
        case .e: return "🄴"
        case .r: return "🅁"
        case .clear: return "🄲"
        case .warn: return "❗"
        }
    }
}

// MARK: - Утилиты

func formatTime(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds > 0 else { return "0:00" }
    let total = Int(seconds)
    let minutes = total / 60
    let secs = total % 60
    return "\(minutes):" + (secs < 10 ? "0\(secs)" : "\(secs)")
}
