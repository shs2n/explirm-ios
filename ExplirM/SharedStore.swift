import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

// MARK: - Общее хранилище приложения и виджетов

enum SharedDefaults {
    static let appGroupID = "group.ru.explir.music"
    static let suite: UserDefaults = UserDefaults(suiteName: appGroupID) ?? .standard

    static func set(_ value: Any?, forKey key: String) {
        suite.set(value, forKey: key)
        UserDefaults.standard.set(value, forKey: key)
    }

    static func string(forKey key: String) -> String? {
        if let v = suite.string(forKey: key) { return v }
        return UserDefaults.standard.string(forKey: key)
    }

    static func double(forKey key: String) -> Double {
        if let o = suite.object(forKey: key), let v = o as? NSNumber { return v.doubleValue }
        if let o = UserDefaults.standard.object(forKey: key), let v = o as? NSNumber { return v.doubleValue }
        return 0
    }

    static func bool(forKey key: String, default def: Bool) -> Bool {
        if let o = suite.object(forKey: key), let v = o as? NSNumber { return v.boolValue }
        if let o = UserDefaults.standard.object(forKey: key), let v = o as? NSNumber { return v.boolValue }
        return def
    }

    static func remove(forKey key: String) {
        suite.removeObject(forKey: key)
        UserDefaults.standard.removeObject(forKey: key)
    }
}

// MARK: - Expires in (7 дней работы приложения)

enum ExpiryStore {
    static let periodDays: Int = 7
    static let periodSeconds: TimeInterval = 7 * 24 * 60 * 60
    static let startKey = "explir_expiry_start"
    static let buildKey = "explir_expiry_build"

    static var storedStartTimestamp: Double {
        SharedDefaults.double(forKey: startKey)
    }

    static var storedBuild: String? {
        SharedDefaults.string(forKey: buildKey)
    }

    static var storedStartDate: Date? {
        let t = storedStartTimestamp
        return t > 0 ? Date(timeIntervalSince1970: t) : nil
    }

    /// Вызывается приложением при запуске. Сбрасывает счётчик при обновлении/переустановке.
    @discardableResult
    static func ensureCycle(build: String) -> Date {
        let now = Date()
        if storedBuild != build || storedStartTimestamp <= 0 {
            SharedDefaults.set(now.timeIntervalSince1970, forKey: startKey)
            SharedDefaults.set(build, forKey: buildKey)
            return now
        }
        return Date(timeIntervalSince1970: storedStartTimestamp)
    }

    static func startDate(for build: String? = nil, now: Date = Date()) -> Date {
        if let build = build, storedBuild != build {
            return now
        }
        return storedStartDate ?? now
    }

    static func remainingSeconds(at date: Date = Date(), start: Date) -> TimeInterval {
        max(0, start.addingTimeInterval(periodSeconds).timeIntervalSince(date))
    }

    static func daysLeft(at date: Date = Date(), start: Date) -> Int {
        let rem = remainingSeconds(at: date, start: start)
        if rem <= 0 { return 0 }
        return max(1, Int(ceil(rem / 86400.0)))
    }

    static func progress(at date: Date = Date(), start: Date) -> Double {
        let rem = remainingSeconds(at: date, start: start)
        return max(0, min(1, rem / periodSeconds))
    }

    static func detailedString(remaining: TimeInterval) -> String {
        let total = max(0, Int(remaining))
        let d = total / 86400
        let h = (total % 86400) / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return String(format: "%d д %02d:%02d:%02d", d, h, m, s)
    }
}

// MARK: - Снимок «Сейчас играет» для виджета

struct SharedNowPlayingSnapshot: Codable, Equatable {
    var title: String
    var artist: String
    var isPlaying: Bool
    var hasTrack: Bool
    var coverData: Data?
    var updatedAt: Double

    static let empty = SharedNowPlayingSnapshot(
        title: "", artist: "", isPlaying: false, hasTrack: false, coverData: nil, updatedAt: 0
    )
}

enum SharedNowPlayingStore {
    static let key = "explir_widget_now_playing"

    static func save(_ snapshot: SharedNowPlayingSnapshot) {
        if let data = try? JSONEncoder().encode(snapshot) {
            SharedDefaults.set(data, forKey: key)
        }
        WidgetShared.reloadWidgets()
    }

    static func load() -> SharedNowPlayingSnapshot {
        guard let data = SharedDefaults.suite.data(forKey: key) ?? UserDefaults.standard.data(forKey: key),
              let snap = try? JSONDecoder().decode(SharedNowPlayingSnapshot.self, from: data) else {
            return .empty
        }
        return snap
    }
}

// MARK: - Команды из интерактивного виджета

enum WidgetPlaybackCommand: String {
    case togglePlay
    case next
    case previous
}

enum SharedWidgetCommand {
    static let commandKey = "explir_widget_command"
    static let nonceKey = "explir_widget_command_nonce"
    static let darwinNotification = "ru.explir.music.widget.command"

    static func send(_ command: WidgetPlaybackCommand) {
        let nonce = Date().timeIntervalSince1970
        SharedDefaults.set(command.rawValue, forKey: commandKey)
        SharedDefaults.set(nonce, forKey: nonceKey)
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterPostNotification(center, CFNotificationName(darwinNotification as CFString), nil, nil, true)
        WidgetShared.reloadWidgets()
    }

    static func latest() -> (command: WidgetPlaybackCommand, nonce: Double)? {
        guard let raw = SharedDefaults.string(forKey: commandKey),
              let cmd = WidgetPlaybackCommand(rawValue: raw) else { return nil }
        return (cmd, SharedDefaults.double(forKey: nonceKey))
    }
}

// MARK: - Настройки виджетов (иконка и Аспекция цвета)

enum WidgetShared {
    static let iconKey = "explir_widget_icon_asset"
    static let aspectKey = "explir_widget_aspect"
    static let iconIDKey = "explir_widget_icon_id"

    static func syncTheme(iconID: String, iconAsset: String, aspectRaw: String) {
        SharedDefaults.set(iconAsset, forKey: iconKey)
        SharedDefaults.set(iconID, forKey: iconIDKey)
        SharedDefaults.set(aspectRaw, forKey: aspectKey)
        reloadWidgets()
    }

    static func iconAssetName() -> String {
        if let s = SharedDefaults.string(forKey: iconKey), !s.isEmpty { return s }
        return "IconPrimary"
    }

    static func aspectRaw() -> String {
        SharedDefaults.string(forKey: aspectKey) ?? "spectrum"
    }

    static func reloadWidgets() {
        #if canImport(WidgetKit)
        if #available(iOS 14.0, *) {
            WidgetCenter.shared.reloadAllTimelines()
        }
        #endif
    }
}
