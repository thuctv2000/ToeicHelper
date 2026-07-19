import SwiftUI
import SwiftData

/// Container phụ thuộc (DI) cho toàn app: gom các service/store dùng chung vào một chỗ,
/// truyền qua Environment thay vì gọi `.shared` rải rác trong view.
///
/// Đợt 1 chỉ *tham chiếu* các singleton hiện có — singleton vẫn tồn tại; việc khai tử
/// `.shared` là của các đợt sau. Nhờ vậy container và `.shared` trỏ cùng một instance.
@MainActor
final class AppDependencies {
    let auth: AuthService
    let entitlements: EntitlementStore
    let notifications: NotificationService
    let progress: ProgressStore
    let listeningStore: ListeningStore
    let speech: SpeechService
    let translator: TranslationService
    /// Store lịch sử Practice Test — không còn `.shared`, khởi tạo tại chỗ (file cũ Application Support/Listening/tests.json).
    let practiceHistory = PracticeTestHistoryStore()

    init(
        auth: AuthService,
        entitlements: EntitlementStore,
        notifications: NotificationService,
        progress: ProgressStore,
        listeningStore: ListeningStore,
        speech: SpeechService,
        translator: TranslationService
    ) {
        self.auth = auth
        self.entitlements = entitlements
        self.notifications = notifications
        self.progress = progress
        self.listeningStore = listeningStore
        self.speech = speech
        self.translator = translator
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

    /// Container thật dùng trong app: trỏ tới các singleton hiện có.
    static func live() -> AppDependencies {
        AppDependencies(
            auth: .shared,
            entitlements: .shared,
            notifications: .shared,
            progress: .shared,
            listeningStore: .shared,
            speech: .shared,
            translator: .shared
        )
    }
}

extension EnvironmentValues {
    @Entry var deps: AppDependencies = .live()
}
