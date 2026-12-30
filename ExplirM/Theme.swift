import SwiftUI
import UIKit
import UserNotifications

// MARK: - Версия

enum AppInfo {
    static var shortVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "7.8"
    }
    static var build: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "6"
    }
    static var version: String { "\(shortVersion)(R\(build))" }
}

// MARK: - Темы оформления

enum AppTheme: String, CaseIterable, Identifiable {
    case light
    case dark
    case oled

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: return "EM7 (Light)"
        case .dark: return "EM7 (Dark)"
        case .oled: return "EM7 (OLED)"
        }
    }
}

enum AspectColor: String, CaseIterable, Identifiable {
    case spectrum
    case blue
    case green
    case white
    case black

    var id: String { rawValue }

    var title: String {
        switch self {
        case .spectrum: return "Спекция"
        case .blue: return "Синий"
        case .green: return "Зелёный"
        case .white: return "Белый"
        case .black: return "Чёрный"
        }
    }

    func isAvailable(for theme: AppTheme) -> Bool {
        switch self {
        case .white: return theme != .light
        case .black: return theme == .light
        default: return true
        }
    }
}

enum MiniPlayerStyle: String, CaseIterable, Identifiable {
    case fill
    case strip
    case none

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fill: return "Заполнение плашки"
        case .strip: return "Полоска"
        case .none: return "Не заполнять"
        }
    }
}

struct AppIconChoice: Identifiable {
    let id: String
    let title: String
    let preview: String
    let alternateName: String?

    static let all: [AppIconChoice] = [
        AppIconChoice(id: "primary", title: "ExplirM", preview: "IconPrimary", alternateName: nil),
        AppIconChoice(id: "elexor", title: "Elexor", preview: "IconElexor", alternateName: "AppIcon-Elexor"),
        AppIconChoice(id: "statask", title: "STATASK", preview: "IconStatask", alternateName: "AppIcon-STATASK"),
        AppIconChoice(id: "muzarity", title: "Muzarity", preview: "IconMuzarity", alternateName: "AppIcon-Muzarity"),
        AppIconChoice(id: "glocate", title: "Glocate", preview: "IconGlocate", alternateName: "AppIcon-Glocate"),
        AppIconChoice(id: "anticenc", title: "Anti-cenc", preview: "IconAnticenc", alternateName: "AppIcon-Anticenc")
    ]
}

struct Palette {
    let ink: Color
    let muted: Color
    let line: Color
    let green: Color
    let greenLight: Color
    let blue: Color
    let link: Color
    let bgTop: Color
    let bgBottom: Color
    let cardTop: Color
    let cardBottom: Color
    let cardBorder: Color
    let coverBlue: Color
    let coverBlueDark: Color
    let inputBackground: Color
    let isDark: Bool

    static func make(_ theme: AppTheme) -> Palette {
        switch theme {
        case .light:
            return Palette(
                ink: Color(red: 0.05, green: 0.05, blue: 0.05),
                muted: Color(red: 0.28, green: 0.34, blue: 0.40),
                line: Color(red: 0.47, green: 0.49, blue: 0.53).opacity(0.4),
                green: Color(red: 0.18, green: 0.49, blue: 0.36),
                greenLight: Color(red: 0.24, green: 0.58, blue: 0.44),
                blue: Color(red: 0.22, green: 0.62, blue: 0.88),
                link: Color(red: 0.23, green: 0.62, blue: 0.88),
                bgTop: Color(red: 0.98, green: 0.99, blue: 1.0),
                bgBottom: Color(red: 0.93, green: 0.96, blue: 0.99),
                cardTop: Color.white,
                cardBottom: Color(red: 0.97, green: 0.98, blue: 0.99),
                cardBorder: Color(red: 0.60, green: 0.63, blue: 0.66),
                coverBlue: Color(red: 0.36, green: 0.56, blue: 0.90),
                coverBlueDark: Color(red: 0.26, green: 0.44, blue: 0.77),
                inputBackground: Color(red: 0.95, green: 0.97, blue: 0.99),
                isDark: false
            )
        case .dark:
            return Palette(
                ink: Color(red: 0.92, green: 0.96, blue: 1.0),
                muted: Color(red: 0.56, green: 0.69, blue: 0.79),
                line: Color(red: 0.25, green: 0.31, blue: 0.37),
                green: Color(red: 0.25, green: 0.69, blue: 0.48),
                greenLight: Color(red: 0.31, green: 0.77, blue: 0.55),
                blue: Color(red: 0.22, green: 0.66, blue: 0.91),
                link: Color(red: 0.35, green: 0.74, blue: 0.97),
                bgTop: Color(red: 0.07, green: 0.09, blue: 0.11),
                bgBottom: Color(red: 0.11, green: 0.14, blue: 0.17),
                cardTop: Color(red: 0.14, green: 0.17, blue: 0.20),
                cardBottom: Color(red: 0.12, green: 0.15, blue: 0.18),
                cardBorder: Color(red: 0.20, green: 0.26, blue: 0.31),
                coverBlue: Color(red: 0.36, green: 0.56, blue: 0.90),
                coverBlueDark: Color(red: 0.20, green: 0.35, blue: 0.64),
                inputBackground: Color(red: 0.10, green: 0.13, blue: 0.16),
                isDark: true
            )
        case .oled:
            return Palette(
                ink: Color(red: 0.96, green: 0.96, blue: 0.96),
                muted: Color(red: 0.62, green: 0.62, blue: 0.62),
                line: Color(red: 0.18, green: 0.18, blue: 0.18),
                green: Color(red: 0.31, green: 0.78, blue: 0.55),
                greenLight: Color(red: 0.38, green: 0.85, blue: 0.62),
                blue: Color(red: 0.24, green: 0.68, blue: 0.93),
                link: Color(red: 0.35, green: 0.74, blue: 0.97),
                bgTop: Color.black,
                bgBottom: Color.black,
                cardTop: Color(red: 0.05, green: 0.05, blue: 0.05),
                cardBottom: Color(red: 0.03, green: 0.03, blue: 0.03),
                cardBorder: Color(red: 0.15, green: 0.15, blue: 0.15),
                coverBlue: Color(red: 0.30, green: 0.42, blue: 0.66),
                coverBlueDark: Color(red: 0.16, green: 0.24, blue: 0.42),
                inputBackground: Color(red: 0.06, green: 0.06, blue: 0.06),
                isDark: true
            )
        }
    }
}

final class ThemeStore: ObservableObject {
    @Published var appearance: AppTheme {
        didSet {
            UserDefaults.standard.set(appearance.rawValue, forKey: "explirm_appearance")
            if !aspectColor.isAvailable(for: appearance) { aspectColor = .spectrum }
        }
    }
    @Published var aspectColor: AspectColor {
        didSet {
            UserDefaults.standard.set(aspectColor.rawValue, forKey: "st_aspect")
            pushWidgetTheme()
        }
    }
    @Published var animations: Bool {
        didSet { UserDefaults.standard.set(animations, forKey: "st_animation") }
    }
    @Published var fastLoad: Bool {
        didSet { UserDefaults.standard.set(fastLoad, forKey: "st_fastload") }
    }
    @Published var crossfade: Bool {
        didSet { UserDefaults.standard.set(crossfade, forKey: "st_crossfade") }
    }
    @Published var crossfadeDuration: Double {
        didSet {
            let allowed: [Double] = [2, 3, 5]
            let value = allowed.contains(crossfadeDuration) ? crossfadeDuration : 3
            if value != crossfadeDuration { crossfadeDuration = value; return }
            UserDefaults.standard.set(crossfadeDuration, forKey: "st_crossfade_duration")
        }
    }
    @Published var mediaword: Bool {
        didSet { UserDefaults.standard.set(mediaword, forKey: "st_mediaword") }
    }
    @Published var playbackMono: Bool {
        didSet { UserDefaults.standard.set(playbackMono, forKey: "st_playback_mono") }
    }
    @Published var bass: Double {
        didSet { UserDefaults.standard.set(bass, forKey: "st_bass") }
    }
    @Published var eqLow: Double {
        didSet { UserDefaults.standard.set(eqLow, forKey: "st_eq_low") }
    }
    @Published var eqMidLow: Double {
        didSet { UserDefaults.standard.set(eqMidLow, forKey: "st_eq_midlow") }
    }
    @Published var eqMid: Double {
        didSet { UserDefaults.standard.set(eqMid, forKey: "st_eq_mid") }
    }
    @Published var eqMidHigh: Double {
        didSet { UserDefaults.standard.set(eqMidHigh, forKey: "st_eq_midhigh") }
    }
    @Published var eqHigh: Double {
        didSet { UserDefaults.standard.set(eqHigh, forKey: "st_eq_high") }
    }

    // Более подробная настройка
    @Published var notifyInApp: Bool {
        didSet { UserDefaults.standard.set(notifyInApp, forKey: "st_notif_inapp") }
    }
    @Published var notifyBackground: Bool {
        didSet {
            UserDefaults.standard.set(notifyBackground, forKey: "st_notif_bg")
            if notifyBackground { ExplirNotify.requestAuthorization() }
        }
    }
    @Published var notifyNewTracks: Bool {
        didSet { UserDefaults.standard.set(notifyNewTracks, forKey: "st_notif_tracks") }
    }
    @Published var notifyNewUpdates: Bool {
        didSet { UserDefaults.standard.set(notifyNewUpdates, forKey: "st_notif_updates") }
    }
    @Published var notifyNewAlbums: Bool {
        didSet { UserDefaults.standard.set(notifyNewAlbums, forKey: "st_notif_albums") }
    }
    @Published var showUpdateBanner: Bool {
        didSet { UserDefaults.standard.set(showUpdateBanner, forKey: "st_show_update_banner") }
    }
    @Published var showContinueHint: Bool {
        didSet { UserDefaults.standard.set(showContinueHint, forKey: "st_show_continue") }
    }
    @Published var miniPlayerStyle: MiniPlayerStyle {
        didSet { UserDefaults.standard.set(miniPlayerStyle.rawValue, forKey: "st_miniplayer_style") }
    }
    @Published var appIcon: String {
        didSet {
            UserDefaults.standard.set(appIcon, forKey: "st_app_icon")
            pushWidgetTheme()
        }
    }
    @Published var menuAddQueue: Bool {
        didSet { UserDefaults.standard.set(menuAddQueue, forKey: "st_menu_add_queue") }
    }
    @Published var menuPlayAfter: Bool {
        didSet { UserDefaults.standard.set(menuPlayAfter, forKey: "st_menu_play_after") }
    }
    @Published var menuShare: Bool {
        didSet { UserDefaults.standard.set(menuShare, forKey: "st_menu_share") }
    }
    @Published var devShowID: Bool {
        didSet { UserDefaults.standard.set(devShowID, forKey: "st_dev_show_id") }
    }
    @Published var devShowState: Bool {
        didSet { UserDefaults.standard.set(devShowState, forKey: "st_dev_show_state") }
    }
    @Published var devLogActions: Bool {
        didSet { UserDefaults.standard.set(devLogActions, forKey: "st_dev_log") }
    }

    init() {
        let d = UserDefaults.standard
        appearance = AppTheme(rawValue: d.string(forKey: "explirm_appearance") ?? AppTheme.light.rawValue) ?? .light
        aspectColor = AspectColor(rawValue: d.string(forKey: "st_aspect") ?? "spectrum") ?? .spectrum
        animations = d.object(forKey: "st_animation") == nil ? true : d.bool(forKey: "st_animation")
        fastLoad = d.object(forKey: "st_fastload") == nil ? false : d.bool(forKey: "st_fastload")
        crossfade = d.object(forKey: "st_crossfade") == nil ? false : d.bool(forKey: "st_crossfade")
        let savedCrossfade = d.object(forKey: "st_crossfade_duration") == nil ? 3.0 : d.double(forKey: "st_crossfade_duration")
        crossfadeDuration = [2.0, 3.0, 5.0].contains(savedCrossfade) ? savedCrossfade : 3.0
        mediaword = d.object(forKey: "st_mediaword") == nil ? false : d.bool(forKey: "st_mediaword")
        playbackMono = d.bool(forKey: "st_playback_mono")
        bass = d.double(forKey: "st_bass")
        eqLow = d.double(forKey: "st_eq_low")
        eqMidLow = d.double(forKey: "st_eq_midlow")
        eqMid = d.double(forKey: "st_eq_mid")
        eqMidHigh = d.double(forKey: "st_eq_midhigh")
        eqHigh = d.double(forKey: "st_eq_high")
        notifyInApp = d.object(forKey: "st_notif_inapp") == nil ? false : d.bool(forKey: "st_notif_inapp")
        notifyBackground = d.object(forKey: "st_notif_bg") == nil ? true : d.bool(forKey: "st_notif_bg")
        notifyNewTracks = d.object(forKey: "st_notif_tracks") == nil ? true : d.bool(forKey: "st_notif_tracks")
        notifyNewUpdates = d.object(forKey: "st_notif_updates") == nil ? true : d.bool(forKey: "st_notif_updates")
        notifyNewAlbums = d.object(forKey: "st_notif_albums") == nil ? true : d.bool(forKey: "st_notif_albums")
        showUpdateBanner = d.object(forKey: "st_show_update_banner") == nil ? false : d.bool(forKey: "st_show_update_banner")
        showContinueHint = d.object(forKey: "st_show_continue") == nil ? true : d.bool(forKey: "st_show_continue")
        miniPlayerStyle = MiniPlayerStyle(rawValue: d.string(forKey: "st_miniplayer_style") ?? "fill") ?? .fill
        appIcon = d.string(forKey: "st_app_icon") ?? "primary"
        menuAddQueue = d.object(forKey: "st_menu_add_queue") == nil ? true : d.bool(forKey: "st_menu_add_queue")
        menuPlayAfter = d.object(forKey: "st_menu_play_after") == nil ? true : d.bool(forKey: "st_menu_play_after")
        menuShare = d.object(forKey: "st_menu_share") == nil ? false : d.bool(forKey: "st_menu_share")
        devShowID = d.bool(forKey: "st_dev_show_id")
        devShowState = d.bool(forKey: "st_dev_show_state")
        devLogActions = d.bool(forKey: "st_dev_log")
        pushWidgetTheme()
    }

    func pushWidgetTheme() {
        let asset = AppIconChoice.all.first(where: { $0.id == appIcon })?.preview ?? "IconPrimary"
        WidgetShared.syncTheme(iconID: appIcon, iconAsset: asset, aspectRaw: aspectColor.rawValue)
    }

    var c: Palette { Palette.make(appearance) }
    var colorScheme: ColorScheme { appearance == .light ? .light : .dark }

    /// Анимация с учётом пользовательской настройки «Анимации».
    func anim(_ a: Animation = .explirSmooth) -> Animation? { animations ? a : nil }

    /// Синхронизирует выбранную в настройках иконку с реально установленной системой.
    func syncAppIcon() {
        let alt = UIApplication.shared.alternateIconName
        if let match = AppIconChoice.all.first(where: { $0.alternateName == alt }) {
            if appIcon != match.id { appIcon = match.id }
        } else if alt == nil, appIcon != "primary" {
            appIcon = "primary"
        }
        pushWidgetTheme()
    }

    var accent: Color {
        switch aspectColor {
        case .spectrum: return c.green
        case .blue: return c.blue
        case .green: return c.green
        case .white: return .white
        case .black: return .black
        }
    }

    var accentGradient: LinearGradient {
        switch aspectColor {
        case .spectrum:
            return LinearGradient(colors: [c.blue, .white, c.green], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .blue:
            return LinearGradient(colors: [c.blue, c.link], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .green:
            return LinearGradient(colors: [c.greenLight, c.green], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .white:
            return LinearGradient(colors: [.white, .white.opacity(0.85)], startPoint: .top, endPoint: .bottom)
        case .black:
            return LinearGradient(colors: [.black, .black.opacity(0.85)], startPoint: .top, endPoint: .bottom)
        }
    }

    var bassText: String {
        (bass > 0 ? "+" : "") + "\(Int(bass)) дБ"
    }

    func resetEqualizer() {
        eqLow = 0
        eqMidLow = 0
        eqMid = 0
        eqMidHigh = 0
        eqHigh = 0
    }

    func resetToDefaults() {
        appearance = .light
        aspectColor = .spectrum
        animations = true
        fastLoad = false
        crossfade = false
        crossfadeDuration = 3.0
        mediaword = false
        playbackMono = false
        bass = 0
        resetEqualizer()
        notifyInApp = false
        notifyBackground = true
        notifyNewTracks = true
        notifyNewUpdates = true
        notifyNewAlbums = true
        showUpdateBanner = false
        showContinueHint = true
        miniPlayerStyle = .fill
        appIcon = "primary"
        menuAddQueue = true
        menuPlayAfter = true
        menuShare = false
        devShowID = false
        devShowState = false
        devLogActions = false
    }
}

// MARK: - Анимации (кривые из веб-клиента: cubic-bezier(.22,1,.36,1))

extension Animation {
    static let explirSmooth = Animation.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.42)
    static let explirQuick = Animation.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.24)
    static let explirSoft = Animation.easeInOut(duration: 0.22)
    static let explirSpring = Animation.spring(response: 0.42, dampingFraction: 0.82)
}

/// Кнопка с плавным нажатием (аналог transform: .15s ease из веб-клиента).
struct ExplirButtonStyle: ButtonStyle {
    var animated: Bool = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && animated ? 0.96 : 1.0)
            .opacity(configuration.isPressed && animated ? 0.92 : 1.0)
            .animation(animated ? .explirQuick : nil, value: configuration.isPressed)
    }
}

// MARK: - Логи действий

struct AppLogEntry: Codable, Identifiable, Hashable {
    let id: String
    let timestamp: Date
    let level: String
    let category: String
    let message: String
    let details: [String: String]

    var formatted: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        let ts = f.string(from: timestamp)
        var out = "[\(ts)] [\(level.uppercased())] [\(category)] \(message)"
        if !details.isEmpty {
            let extra = details.keys.sorted().map { "\($0)=\(details[$0] ?? "")" }.joined(separator: " ")
            out += " | " + extra
        }
        return out
    }
}

final class ActionLogStore: ObservableObject {
    static let shared = ActionLogStore()
    @Published var entries: [AppLogEntry] = []
    private let entriesKey = "st_log_entries"

    init() {
        if let data = UserDefaults.standard.data(forKey: entriesKey),
           let list = try? JSONDecoder().decode([AppLogEntry].self, from: data) {
            entries = list
        }
    }

    var lines: [String] { entries.map { $0.formatted } }

    func append(level: String, category: String, message: String, details: [String: String] = [:]) {
        var cleanDetails: [String: String] = [:]
        for (k, v) in details where !v.isEmpty { cleanDetails[k] = v }
        let entry = AppLogEntry(
            id: UUID().uuidString,
            timestamp: Date(),
            level: level,
            category: category,
            message: message,
            details: cleanDetails
        )
        entries.insert(entry, at: 0)
        if entries.count > 800 { entries.removeLast(entries.count - 800) }
        if let data = try? JSONEncoder().encode(entries) {
            UserDefaults.standard.set(data, forKey: entriesKey)
        }
    }

    func clear() {
        entries = []
        UserDefaults.standard.removeObject(forKey: entriesKey)
        UserDefaults.standard.removeObject(forKey: "st_log_lines")
    }

    func exportText() -> String {
        entries.reversed().map { $0.formatted }.joined(separator: "\n")
    }
}

enum ActionLog {
    static func log(_ text: String, category: String = "app", level: String = "info", details: [String: String] = [:]) {
        guard UserDefaults.standard.bool(forKey: "st_dev_log") else { return }
        let work = {
            ActionLogStore.shared.append(level: level, category: category, message: text, details: details)
        }
        if Thread.isMainThread { work() } else { DispatchQueue.main.async(execute: work) }
    }
}

// MARK: - Уведомления

extension Notification.Name {
    static let explirInAppNotify = Notification.Name("explir_in_app_notify")
}

enum ExplirNotify {
    private struct PendingItem {
        let title: String
        let body: String
        let id: String
        let userInfo: [String: Any]
    }

    private static var pending: [PendingItem] = []

    static func flag(_ key: String, default def: Bool) -> Bool {
        let d = UserDefaults.standard
        if d.object(forKey: key) == nil { return def }
        return d.bool(forKey: key)
    }

    static func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                if granted {
                    flushPending()
                    ExpiryManager.shared.scheduleNotificationsIfNeeded()
                    checkUpdateAndNotify()
                }
            }
        }
    }

    static func inApp(_ text: String) {
        guard flag("st_notif_inapp", default: false) else { return }
        NotificationCenter.default.post(name: .explirInAppNotify, object: text)
    }

    static func local(title: String, body: String, id: String, userInfo: [String: Any] = [:]) {
        guard flag("st_notif_bg", default: true) else { return }
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            DispatchQueue.main.async {
                let status = settings.authorizationStatus
                let content = UNMutableNotificationContent()
                content.title = title
                content.body = body
                content.sound = .default
                if !userInfo.isEmpty { content.userInfo = userInfo }
                if status == .authorized || status == .provisional || status == .ephemeral {
                    center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
                    ActionLog.log("Отправлено уведомление: \(title)", category: "notifications", details: ["id": id, "body": body])
                } else if status == .notDetermined {
                    if pending.contains(where: { $0.id == id }) { return }
                    pending.append(PendingItem(title: title, body: body, id: id, userInfo: userInfo))
                }
            }
        }
    }

    static func flushPending() {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            DispatchQueue.main.async {
                let status = settings.authorizationStatus
                guard status == .authorized || status == .provisional || status == .ephemeral else { return }
                let items = pending
                pending.removeAll()
                for item in items {
                    let content = UNMutableNotificationContent()
                    content.title = item.title
                    content.body = item.body
                    content.sound = .default
                    if !item.userInfo.isEmpty { content.userInfo = item.userInfo }
                    center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: nil))
                }
                if !items.isEmpty {
                    ActionLog.log("Отправлено отложенных уведомлений: \(items.count)", category: "notifications")
                }
            }
        }
    }

    static func newTracks(count: Int, names: [String]) {
        let body = count == 1 ? "Новый трек: \(names.first ?? "")" : "Новые треки: \(count)"
        if flag("st_notif_tracks", default: true) {
            local(title: "Новые треки", body: body, id: "tracks-\(Date().timeIntervalSince1970)")
        }
        inApp(body)
        ActionLog.log("Новые треки: \(count)", category: "library", details: ["names": names.joined(separator: ", ")])
    }

    static func newAlbums(count: Int, names: [String]) {
        let body = count == 1 ? "Новый альбом: \(names.first ?? "")" : "Новые альбомы: \(count)"
        if flag("st_notif_albums", default: true) {
            local(title: "Новые альбомы", body: body, id: "albums-\(Date().timeIntervalSince1970)")
        }
        inApp(body)
        ActionLog.log("Новые альбомы: \(count)", category: "library", details: ["names": names.joined(separator: ", ")])
    }

    static func trackDownloaded(title: String, id: String, size: Int64) {
        let body = "Трек «\(title)» скачан и доступен офлайн"
        local(
            title: "Скачивание завершено",
            body: body,
            id: "download-\(id)",
            userInfo: ["route": "downloads"]
        )
        inApp(body)
        ActionLog.log("Скачивание трека завершено", category: "library", details: ["id": id, "title": title, "bytes": "\(size)"])
    }

    static func downloadsBatchFinished(count: Int, failed: Int) {
        let body = failed > 0 ? "Скачано треков: \(count), ошибок: \(failed)" : "Скачано треков: \(count)"
        local(title: "Пакетное скачивание завершено", body: body, id: "downloads-batch-\(Date().timeIntervalSince1970)")
        inApp(body)
        ActionLog.log("Пакетное скачивание завершено", category: "library", details: ["count": "\(count)", "failed": "\(failed)"])
    }

    static func updateAvailable(_ release: String, info: UpdateInfo? = nil) {
        guard flag("st_notif_updates", default: true) else { return }
        let d = UserDefaults.standard
        guard d.string(forKey: "explir_notified_update") != release else { return }
        d.set(release, forKey: "explir_notified_update")
        let body = "Доступно обновление Swifted \(release)"
        local(
            title: "Обновление ExplirM",
            body: body,
            id: "update-\(release)",
            userInfo: ["route": "update", "release": release]
        )
        inApp(body)
        ActionLog.log("Доступно обновление", category: "updates", details: ["release": release])
    }

    static func checkUpdateAndNotify() {
        Task {
            let check = await APIClient.shared.checkClientUpdate()
            if check.hasUpdate, let info = check.info {
                await MainActor.run {
                    updateAvailable(info.release, info: info)
                }
            }
        }
    }
}

// MARK: - Liquid Glass

struct GlassGroup<Content: View>: View {
    let spacing: CGFloat?
    let content: Content

    init(spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

extension View {
    @ViewBuilder
    func glassCard(radius: CGFloat = 18) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            self
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 1))
        }
    }

    @ViewBuilder
    func glassPill(radius: CGFloat = 27, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            if interactive {
                self.glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            } else {
                self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            }
        } else {
            self
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 1))
                .shadow(color: Color.black.opacity(0.10), radius: 10, x: 0, y: 4)
        }
    }
}

// MARK: - Фон

struct AppBackground: View {
    @EnvironmentObject private var theme: ThemeStore

    var body: some View {
        ZStack {
            LinearGradient(gradient: Gradient(colors: [theme.c.bgTop, theme.c.bgBottom]), startPoint: .top, endPoint: .bottom)
            if theme.appearance != .oled {
                Circle().fill(theme.c.green.opacity(theme.c.isDark ? 0.16 : 0.10)).frame(width: 320, height: 320).blur(radius: 90).offset(x: -150, y: -260)
                Circle().fill(theme.c.blue.opacity(theme.c.isDark ? 0.16 : 0.12)).frame(width: 300, height: 300).blur(radius: 90).offset(x: 160, y: 280)
            }
        }
        .ignoresSafeArea()
    }
}
