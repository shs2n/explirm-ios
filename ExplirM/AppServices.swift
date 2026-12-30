import Foundation
import Combine
import UIKit
import UserNotifications

// MARK: - Ориентация (реальный ландшафт MuzarBig)

final class OrientationManager {
    static let shared = OrientationManager()
    var landscapeOnly: Bool = false

    var mask: UIInterfaceOrientationMask {
        landscapeOnly ? .landscape : .portrait
    }

    func setLandscape(_ enabled: Bool) {
        landscapeOnly = enabled
        DispatchQueue.main.async {
            if #available(iOS 16.0, *) {
                let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                for scene in scenes {
                    let prefs = UIWindowScene.GeometryPreferences.iOS(interfaceOrientations: enabled ? .landscape : .portrait)
                    scene.requestGeometryUpdate(prefs) { _ in }
                    for window in scene.windows {
                        window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
                    }
                }
            }
            UIDevice.current.setValue(
                (enabled ? UIInterfaceOrientation.landscapeRight : UIInterfaceOrientation.portrait).rawValue,
                forKey: "orientation"
            )
            UIViewController.attemptRotationToDeviceOrientation()
        }
    }
}

// MARK: - AppDelegate

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        NotificationManager.shared.configure()
        ExpiryManager.shared.bootstrap()
        return true
    }

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        OrientationManager.shared.mask
    }
}

// MARK: - ExpiryManager (7 дней работы приложения)

final class ExpiryManager: ObservableObject {
    static let shared = ExpiryManager()

    @Published private(set) var start: Date = Date()
    @Published private(set) var remaining: TimeInterval = ExpiryStore.periodSeconds
    @Published private(set) var daysLeft: Int = ExpiryStore.periodDays

    private var timer: Timer?
    private var bootstrapped = false
    private var lastRefresh: TimeInterval = 0

    var endDate: Date { start.addingTimeInterval(ExpiryStore.periodSeconds) }
    var progress: Double { max(0, min(1, remaining / ExpiryStore.periodSeconds)) }
    var detailedRemaining: String { ExpiryStore.detailedString(remaining: remaining) }
    var isExpired: Bool { remaining <= 0 }

    func bootstrap() {
        guard !bootstrapped else { refresh(force: true); return }
        bootstrapped = true
        let build = AppInfo.version
        let stored = ExpiryStore.storedBuild
        let ts = ExpiryStore.storedStartTimestamp
        if stored != build || ts <= 0 {
            resetCycle(build: build)
        } else {
            start = Date(timeIntervalSince1970: ts)
            refresh(force: true)
            ExpiryNotifier.schedule(start: start, build: build)
        }
        let t = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in self?.refresh(force: false) }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func resetCycle(build: String = AppInfo.version) {
        let now = Date()
        SharedDefaults.set(now.timeIntervalSince1970, forKey: ExpiryStore.startKey)
        SharedDefaults.set(build, forKey: ExpiryStore.buildKey)
        UserDefaults.standard.removeObject(forKey: "explir_expiry_warn_sent")
        UserDefaults.standard.removeObject(forKey: "explir_expiry_zero_sent")
        start = now
        refresh(force: true)
        ExpiryNotifier.schedule(start: start, build: build)
        WidgetShared.reloadWidgets()
        ActionLog.log("Expiry: счётчик сброшен для \(build), 7 дней", category: "expiry")
    }

    func refresh(force: Bool) {
        let now = Date()
        if !force && now.timeIntervalSince1970 - lastRefresh < 0.5 { return }
        lastRefresh = now.timeIntervalSince1970
        let rem = ExpiryStore.remainingSeconds(at: now, start: start)
        let days = ExpiryStore.daysLeft(at: now, start: start)
        if force || abs(rem - remaining) >= 0.5 || days != daysLeft {
            remaining = rem
            daysLeft = days
        }
    }

    func scheduleNotificationsIfNeeded() {
        ExpiryNotifier.schedule(start: start, build: AppInfo.version)
    }
}

enum ExpiryNotifier {
    static let warnID = "explir-expiry-warn-1"
    static let zeroID = "explir-expiry-zero"
    static let urgentID = "explir-expiry-urgent"
    static let allIDs = [warnID, zeroID, urgentID]
    private static let warnSentKey = "explir_expiry_warn_sent"
    private static let zeroSentKey = "explir_expiry_zero_sent"

    static func schedule(start: Date, build: String) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: allIDs)
        guard ExplirNotify.flag("st_notif_bg", default: true) else { return }
        let now = Date()
        let end = start.addingTimeInterval(ExpiryStore.periodSeconds)
        let warnDate = end.addingTimeInterval(-86400)
        let cycleKey = "\(build)|\(Int(start.timeIntervalSince1970))"
        let defaults = UserDefaults.standard

        center.getNotificationSettings { settings in
            let status = settings.authorizationStatus
            guard status == .authorized || status == .provisional || status == .ephemeral else { return }

            func makeContent(_ title: String, _ body: String) -> UNMutableNotificationContent {
                let c = UNMutableNotificationContent()
                c.title = title
                c.body = body
                c.sound = .default
                c.userInfo = ["route": "package"]
                return c
            }

            func scheduleAt(_ id: String, _ title: String, _ body: String, _ date: Date) {
                let interval = date.timeIntervalSince(now)
                guard interval > 0.5 else { return }
                let req = UNNotificationRequest(
                    identifier: id,
                    content: makeContent(title, body),
                    trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, interval), repeats: false)
                )
                center.add(req)
            }

            func scheduleNow(_ id: String, _ title: String, _ body: String) {
                let req = UNNotificationRequest(identifier: id, content: makeContent(title, body), trigger: nil)
                center.add(req)
            }

            // 1) Когда Expires in доходит до 1 дня
            if defaults.string(forKey: warnSentKey) != cycleKey {
                if warnDate.timeIntervalSince(now) > 0.5 {
                    scheduleAt(warnID, "Пора перезалить приложение", "До окончания срока работы приложения остался 1 день. Перезалейте IPA.", warnDate)
                } else {
                    defaults.set(cycleKey, forKey: warnSentKey)
                    scheduleNow(warnID, "Пора перезалить приложение", "До окончания срока работы приложения остался 1 день. Перезалейте IPA.")
                }
            }

            // 2) Когда счётчик доходит до 0: повтор «Пора перезалить» + срочное уведомление
            if defaults.string(forKey: zeroSentKey) != cycleKey {
                if end.timeIntervalSince(now) > 1.5 {
                    scheduleAt(zeroID, "Пора перезалить приложение", "Срок работы приложения истёк. Перезалейте его сейчас.", end)
                    scheduleAt(urgentID, "Срочно перезалейте приложение", "Приложение больше не сможет работать. Перезалейте IPA немедленно.", end.addingTimeInterval(1))
                    defaults.set(cycleKey, forKey: zeroSentKey)
                } else {
                    defaults.set(cycleKey, forKey: zeroSentKey)
                    scheduleNow(zeroID, "Пора перезалить приложение", "Срок работы приложения истёк. Перезалейте его сейчас.")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        scheduleNow(urgentID, "Срочно перезалейте приложение", "Приложение больше не сможет работать. Перезалейте IPA немедленно.")
                    }
                }
            }
        }
    }
}

// MARK: - Уведомления: делегат, разрешение, переходы

extension Notification.Name {
    static let explirOpenUpdateDetails = Notification.Name("explir_open_update_details")
    static let explirOpenPackageInfo = Notification.Name("explir_open_package_info")
    static let explirNotificationPermissionChanged = Notification.Name("explir_notification_permission_changed")
}

final class NotificationManager: NSObject, UNUserNotificationCenterDelegate, ObservableObject {
    static let shared = NotificationManager()

    @Published var showPermissionPrompt: Bool = false
    @Published var pendingUpdateRelease: String? = nil
    @Published var pendingPackageInfo: Bool = false

    private let answeredKey = "explir_notif_prompt_answered"
    private var configured = false

    func configure() {
        UNUserNotificationCenter.current().delegate = self
        guard !configured else { return }
        configured = true
        let answered = UserDefaults.standard.bool(forKey: answeredKey)
        DispatchQueue.main.async { [weak self] in
            self?.showPermissionPrompt = !answered
        }
    }

    func answerPrompt(allow: Bool) {
        UserDefaults.standard.set(true, forKey: answeredKey)
        DispatchQueue.main.async { [weak self] in
            self?.showPermissionPrompt = false
            NotificationCenter.default.post(name: .explirNotificationPermissionChanged, object: allow)
        }
        if allow {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                DispatchQueue.main.async {
                    if granted {
                        ActionLog.log("Уведомления: разрешены", category: "notifications")
                    } else {
                        ActionLog.log("Уведомления: системное разрешение отклонено", category: "notifications", level: "warn")
                    }
                    ExplirNotify.flushPending()
                    ExpiryManager.shared.scheduleNotificationsIfNeeded()
                    ExplirNotify.checkUpdateAndNotify()
                }
            }
        } else {
            ActionLog.log("Уведомления: пользователь отказался", category: "notifications")
        }
    }

    func takePendingUpdate() -> String? {
        let r = pendingUpdateRelease
        pendingUpdateRelease = nil
        return r
    }

    func takePendingPackage() -> Bool {
        let v = pendingPackageInfo
        pendingPackageInfo = false
        return v
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let info = response.notification.request.content.userInfo
        let route = (info["route"] as? String) ?? ""
        let release = info["release"] as? String
        DispatchQueue.main.async {
            if route == "update" {
                self.pendingUpdateRelease = release ?? ""
                NotificationCenter.default.post(name: .explirOpenUpdateDetails, object: release ?? "")
            } else if route == "package" {
                self.pendingPackageInfo = true
                NotificationCenter.default.post(name: .explirOpenPackageInfo, object: nil)
            }
        }
        completionHandler()
    }
}
