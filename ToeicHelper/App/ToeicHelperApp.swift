import SwiftUI
import SwiftData
import UserNotifications
#if canImport(FirebaseCore)
import FirebaseCore
#endif
#if canImport(FirebaseMessaging)
import FirebaseMessaging
#endif
#if os(iOS)
import UIKit
#endif

#if os(iOS)
/// Nhận callback đăng ký remote notification (APNs) và chuyển tiếp token cho FirebaseMessaging.
final class ToeicHelperAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = NotificationService.shared
        #if canImport(FirebaseMessaging)
        NotificationService.shared.configureFirebaseMessaging()
        #endif
        return true
    }

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        #if canImport(FirebaseMessaging)
        NotificationService.shared.setAPNSToken(deviceToken)
        #endif
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        print("ToeicHelperAppDelegate: đăng ký remote notification thất bại - \(error.localizedDescription)")
    }
}
#endif

@main
struct ToeicHelperApp: App {
    @StateObject private var auth = AuthService.shared
    @StateObject private var deepLinkRouter = DeepLinkRouter.shared
    /// Dùng chính `AppDependencies.shared` chứ không dựng `live()` riêng: nếu hai cái
    /// khác nhau thì view nào không kế thừa environment (sheet cửa sổ riêng trên macOS,
    /// preview) sẽ rơi về default và nhận một container KHÁC phần còn lại của app.
    private let deps = AppDependencies.shared
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppAppearance.defaultsKey) private var appearanceRaw: String = AppAppearance.system.rawValue
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding: Bool = false

    #if os(iOS)
    @UIApplicationDelegateAdaptor(ToeicHelperAppDelegate.self) private var appDelegate
    #endif

    init() {
        #if canImport(FirebaseCore)
        if FirebaseApp.app() == nil, FirebaseAppConfigurator.isGoogleServicePlistPresent {
            FirebaseApp.configure()
        }
        #endif
        #if os(macOS)
        UNUserNotificationCenter.current().delegate = NotificationService.shared
        #if canImport(FirebaseMessaging)
        NotificationService.shared.configureFirebaseMessaging()
        #endif
        #endif
        NotificationService.shared.refreshAuthorizationStatus()
        NotificationService.shared.restoreDailyReminderIfNeeded()
        // Dọn file ghi âm Shadowing của các phiên trước. Chạy lúc khởi động vì khi đó chắc chắn
        // không có phiên nào đang phát lại bản ghi của mình.
        SpeechRecognitionService.cleanupOldRecordings()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let userID = auth.userID {
                    ContentView(userID: userID)
                } else {
                    ProgressView()
                        .onAppear { auth.signInIfNeeded() }
                }
            }
            .environmentObject(deepLinkRouter)
            .environment(\.deps, deps)
            .environmentObject(deps.auth)
            .environmentObject(deps.entitlements)
            .environmentObject(deps.progress)
            .environmentObject(deps.listeningStore)
            .onOpenURL { url in
                deepLinkRouter.handle(url: url)
            }
            .task {
                await deps.progress.syncNow()
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    Task { await deps.progress.syncNow() }
                }
            }
            .preferredColorScheme((AppAppearance(rawValue: appearanceRaw) ?? .system).colorScheme)
            #if os(iOS)
            .fullScreenCover(isPresented: Binding(
                get: { !hasSeenOnboarding },
                set: { isPresented in hasSeenOnboarding = !isPresented }
            )) {
                OnboardingView {
                    hasSeenOnboarding = true
                }
            }
            #endif
        }
        .modelContainer(for: [Vocabulary.self, FlashCard.self, StudySet.self])
    }
}
