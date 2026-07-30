import SwiftUI
import SwiftData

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
    /// Client + cache hộp thư thông báo — thay cho `NotificationAPIClient.shared` / `NotificationInboxCache.shared`.
    let notificationAPI: NotificationAPIClient
    let notificationCache: NotificationInboxCache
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
        translator: TranslationProviding,
        notificationAPI: NotificationAPIClient,
        notificationCache: NotificationInboxCache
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
        self.notificationAPI = notificationAPI
        self.notificationCache = notificationCache
    }

    // MARK: - Factory repository SwiftData
    // Repo cần `ModelContext` — chỉ có ở SwiftUI environment, không tồn tại lúc `live()` chạy.
    // Vì vậy tạo tại view (truyền `modelContext` vào factory) thay vì giữ sẵn trong container:
    // đây là cách ít xâm lấn nhất, không phải luồn ModelContext qua init của container.

    /// Repo cho từ vựng người dùng (Notepad list). Dựng từ `modelContext` của view.
    func makeVocabularyRepository(_ context: ModelContext) -> any VocabularyRepository {
        SwiftDataVocabularyRepository(modelContext: context)
    }

    /// Repo cho StudySet/FlashCard (gom từ Notepad + Luyện nghe). `ownerUserID` lấy từ auth.
    func makeFlashCardRepository(_ context: ModelContext) -> any FlashCardRepository {
        SwiftDataFlashCardRepository(modelContext: context, currentUserID: { [auth] in auth.userID })
    }

    // MARK: - Factory scorer phát âm

    /// Chọn scorer cho Shadowing theo entitlement — thay cho việc view gọi thẳng `EntitlementStore.shared`.
    /// premium = `AzurePronunciationScorer` (mọi lỗi fallback êm về LCS), free = `LocalMatchScorer`.
    func makeScorer(isPremium: Bool) -> PronunciationScoring {
        Self.makeScorer(isPremium: isPremium)
    }

    /// Static để test được (inject `isPremium: Bool`) mà không cần dựng container / StoreKit.
    static func makeScorer(isPremium: Bool) -> PronunciationScoring {
        isPremium ? AzurePronunciationScorer() : LocalMatchScorer()
    }

    /// Container thật dùng trong app: tự dựng tầng data Listening và nối các phụ thuộc.
    static func live() -> AppDependencies {
        let apiClient = ListeningAPIClient()
        let audioCache = ListeningAudioCache()
        let listeningCache = ListeningCache(audioCache: audioCache)
        let notificationAPI = NotificationAPIClient()
        let notifications = NotificationService.shared
        notifications.apiClient = notificationAPI
        return AppDependencies(
            auth: .shared,
            entitlements: .shared,
            notifications: notifications,
            apiClient: apiClient,
            listeningCache: listeningCache,
            audioCache: audioCache,
            progress: ProgressStore(reporter: LiveProgressReporter(api: apiClient)),
            listeningStore: ListeningStore(catalog: apiClient, cache: listeningCache),
            speech: .shared,
            translator: TranslationService(),
            notificationAPI: notificationAPI,
            notificationCache: NotificationInboxCache()
        )
    }
}

extension AppDependencies {
    /// Container dùng chung cho preview/`@Entry` default.
    ///
    /// KHÔNG để default là `.live()`: `@Entry` sinh ra `static var defaultValue` (computed),
    /// nên mỗi lần đọc `\.deps` ngoài cây đã inject sẽ dựng MỘT container mới — view nhận
    /// `ListeningStore`/`ProgressStore`/cache khác hẳn phần còn lại của app, và `live()` còn
    /// ghi đè `NotificationService.shared.apiClient` như một side effect. Dùng `static let`
    /// để mọi lần chạm default đều trả về cùng một instance.
    static let shared = AppDependencies.live()
}

extension EnvironmentValues {
    @Entry var deps: AppDependencies = .shared
}
