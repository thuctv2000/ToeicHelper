import SwiftUI

/// Container phụ thuộc (DI) cho toàn app — composition root: TỰ TẠO các service/store tầng data
/// (API client, cache, ListeningStore, ProgressStore, translator...) và wire dependency giữa chúng,
/// truyền qua Environment thay vì gọi `.shared` rải rác trong view.
///
/// Chỉ còn tham chiếu `.shared` cho các service có lifecycle global thật:
/// `AuthService`, `EntitlementStore`, `NotificationService` (+ `SpeechService` tạm thời).
@MainActor
final class AppDependencies {
    let auth: AuthService
    let entitlements: EntitlementStore
    let notifications: NotificationService
    /// Client backend Listening — dùng trực tiếp cho các endpoint ngoài protocol (stats, delete account).
    let apiClient: ListeningAPIClient
    let listeningCache: ListeningCache
    let audioCache: ListeningAudioCache
    let progress: ProgressStore
    let listeningStore: ListeningStore
    let speech: SpeechService
    let translator: TranslationProviding
    /// Store lịch sử Practice Test — không còn `.shared`, khởi tạo tại chỗ (file cũ Application Support/Listening/tests.json).
    let practiceHistory = PracticeTestHistoryStore()

    init(
        auth: AuthService,
        entitlements: EntitlementStore,
        notifications: NotificationService,
        apiClient: ListeningAPIClient,
        listeningCache: ListeningCache,
        audioCache: ListeningAudioCache,
        progress: ProgressStore,
        listeningStore: ListeningStore,
        speech: SpeechService,
        translator: TranslationProviding
    ) {
        self.auth = auth
        self.entitlements = entitlements
        self.notifications = notifications
        self.apiClient = apiClient
        self.listeningCache = listeningCache
        self.audioCache = audioCache
        self.progress = progress
        self.listeningStore = listeningStore
        self.speech = speech
        self.translator = translator
    }

    /// Container thật dùng trong app: tự dựng tầng data Listening và nối các phụ thuộc.
    static func live() -> AppDependencies {
        let apiClient = ListeningAPIClient()
        let audioCache = ListeningAudioCache()
        let listeningCache = ListeningCache(audioCache: audioCache)
        return AppDependencies(
            auth: .shared,
            entitlements: .shared,
            notifications: .shared,
            apiClient: apiClient,
            listeningCache: listeningCache,
            audioCache: audioCache,
            progress: ProgressStore(reporter: LiveProgressReporter(api: apiClient)),
            listeningStore: ListeningStore(catalog: apiClient, cache: listeningCache),
            speech: .shared,
            translator: TranslationService()
        )
    }
}

extension EnvironmentValues {
    @Entry var deps: AppDependencies = .live()
}
