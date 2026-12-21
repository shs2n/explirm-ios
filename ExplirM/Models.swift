import Foundation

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

    var durationValue: Double { duration ?? 0 }

    var albumName: String {
        if let album = album, !album.isEmpty { return album }
        return "Single"
    }
}

struct TracksResponse: Codable {
    let ok: Bool?
    let tracks: [Track]?
}

struct Album: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let artists: String?
    let cover_url: String?
    let created_at: String?
}

struct AlbumsResponse: Codable {
    let ok: Bool?
    let albums: [Album]?
}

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

func formatTime(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds > 0 else { return "0:00" }
    let total = Int(seconds)
    let minutes = total / 60
    let secs = total % 60
    return "\(minutes):" + (secs < 10 ? "0\(secs)" : "\(secs)")
}
