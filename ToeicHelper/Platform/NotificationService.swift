import Foundation
import Combine
import UserNotifications
#if canImport(FirebaseMessaging)
import FirebaseMessaging
#endif
#if os(iOS)
import UIKit
#endif

/// Quản lý toàn bộ vòng đời thông báo local + push (FCM): xin quyền, đăng ký/hủy device token,
/// lên lịch nhắc học hằng ngày, và điều hướng deep link khi người dùng bấm vào thông báo.
/// Khi chưa link package FirebaseMessaging (`canImport` false), phần FCM bị vô hiệu hoá nhưng
/// local notification + deep link vẫn hoạt động bình thường.
@MainActor
final class NotificationService: NSObject, ObservableObject {
    static let shared = NotificationService()

    @Published private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined
    @Published private(set) var unreadCount: Int = 0

    /// Client API thông báo — inject từ composition root (`AppDependencies.live()`) thay cho `.shared`.
    /// Mặc định tự dựng một instance để singleton dùng được kể cả trước khi wire.
    var apiClient = NotificationAPIClient()

    // MARK: - UserDefaults keys

    private enum Keys {
        static let dailyReminderEnabled = "dailyReminderEnabled"
        static let dailyReminderHour = "dailyReminderHour"
        static let dailyReminderMinute = "dailyReminderMinute"
        static let notifyReminders = "notifyReminders"
        static let notifyContent = "notifyContent"
        static let notifyGeneral = "notifyGeneral"
    }

    private static let dailyReminderIdentifier = "daily-reminder"

    private let defaults = UserDefaults.standard

    var dailyReminderEnabled: Bool {
        get { defaults.bool(forKey: Keys.dailyReminderEnabled) }
        set { defaults.set(newValue, forKey: Keys.dailyReminderEnabled) }
    }

    var dailyReminderHour: Int {
        get {
            defaults.object(forKey: Keys.dailyReminderHour) as? Int ?? 19
        }
        set { defaults.set(newValue, forKey: Keys.dailyReminderHour) }
    }

    var dailyReminderMinute: Int {
        get {
            defaults.object(forKey: Keys.dailyReminderMinute) as? Int ?? 0
        }
        set { defaults.set(newValue, forKey: Keys.dailyReminderMinute) }
    }

    var notifyReminders: Bool {
        get { defaults.object(forKey: Keys.notifyReminders) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.notifyReminders) }
    }

    var notifyContent: Bool {
        get { defaults.object(forKey: Keys.notifyContent) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.notifyContent) }
    }

    var notifyGeneral: Bool {
        get { defaults.object(forKey: Keys.notifyGeneral) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.notifyGeneral) }
    }

    private override init() {
        super.init()
    }

    // MARK: - Quyền thông báo

    func refreshAuthorizationStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            Task { @MainActor in
                self?.authorizationStatus = settings.authorizationStatus
            }
        }
    }

    @discardableResult
    func requestPermission() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(
                options: [.alert, .sound, .badge]
            )
            refreshAuthorizationStatus()
            #if os(iOS)
            if granted {
                UIApplication.shared.registerForRemoteNotifications()
            }
            #endif
            return granted
        } catch {
            print("NotificationService: xin quyền thông báo thất bại - \(error.localizedDescription)")
            refreshAuthorizationStatus()
            return false
        }
    }

    func openSystemSettings() {
        #if os(iOS)
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
        #endif
    }

    // MARK: - Badge

    func setBadge(_ count: Int) {
        unreadCount = count
        UNUserNotificationCenter.current().setBadgeCount(count) { error in
            if let error {
                print("NotificationService: cập nhật badge thất bại - \(error.localizedDescription)")
            }
        }
    }

    // MARK: - Nhắc học hằng ngày

    func scheduleDailyReminder(hour: Int, minute: Int) {
        dailyReminderHour = hour
        dailyReminderMinute = minute
        dailyReminderEnabled = true

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.dailyReminderIdentifier])

        let content = UNMutableNotificationContent()
        content.title = "Đến giờ luyện nghe TOEIC 🎧"
        content.body = "Dành vài phút luyện nghe hôm nay để giữ phong độ nhé!"
        content.sound = .default
        content.userInfo = ["deeplink": "toeichelper://tab/nghe"]

        var dateComponents = DateComponents()
        dateComponents.hour = hour
        dateComponents.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)

        let request = UNNotificationRequest(
            identifier: Self.dailyReminderIdentifier,
            content: content,
            trigger: trigger
        )
        center.add(request) { error in
            if let error {
                print("NotificationService: lên lịch nhắc học thất bại - \(error.localizedDescription)")
            }
        }
    }

    func cancelDailyReminder() {
        dailyReminderEnabled = false
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: [Self.dailyReminderIdentifier]
        )
    }

    /// Gọi khi khởi động app để đảm bảo lịch nhắc khớp với cài đặt đã lưu.
    func restoreDailyReminderIfNeeded() {
        guard dailyReminderEnabled else { return }
        scheduleDailyReminder(hour: dailyReminderHour, minute: dailyReminderMinute)
    }

    // MARK: - FCM device registration

    #if canImport(FirebaseMessaging)
    func configureFirebaseMessaging() {
        Messaging.messaging().delegate = self
    }

    func setAPNSToken(_ deviceToken: Data) {
        Messaging.messaging().apnsToken = deviceToken
    }
    #endif

    func unregisterDevice() {
        #if canImport(FirebaseMessaging)
        guard let token = Messaging.messaging().fcmToken else { return }
        Task {
            do {
                try await apiClient.unregisterDevice(fcmToken: token)
            } catch {
                print("NotificationService: hủy đăng ký device thất bại - \(error.localizedDescription)")
            }
        }
        #endif
    }
}

// MARK: - UNUserNotificationCenterDelegate

extension NotificationService: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        Task { @MainActor in
            let deeplink = userInfo["deeplink"] as? String
            DeepLinkRouter.shared.handle(deeplinkString: deeplink)
        }
        completionHandler()
    }
}

// MARK: - MessagingDelegate

#if canImport(FirebaseMessaging)
extension NotificationService: MessagingDelegate {
    nonisolated func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        guard let fcmToken else { return }
        Task { @MainActor in
            do {
                try await apiClient.registerDevice(fcmToken: fcmToken)
            } catch {
                print("NotificationService: đăng ký device thất bại - \(error.localizedDescription)")
            }
        }
    }
}
#endif
