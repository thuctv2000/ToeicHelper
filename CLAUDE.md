# ToeicHelper

Ứng dụng SwiftUI đa nền tảng (iOS + macOS) hỗ trợ học TOEIC bằng tiếng Việt: từ vựng (SwiftData + SRS) và luyện nghe (backend riêng). Có auth Firebase, premium qua StoreKit 2, notifications.

## Kiến trúc

Pattern: **MVVM + Repository**, DI qua `AppDependencies` (không framework). Cấu trúc thư mục **feature-first**:

```
ToeicHelper/
├── App/            # ToeicHelperApp, ContentView, DeepLinkRouter, AppDependencies
├── Features/       # mỗi feature gói View + ViewModel (+ model nhỏ của màn):
│                   #   Notepad/ Vocabulary/ FlashCards/(PracticeTest/ Import/)
│                   #   Listening/(Home/ LessonList/ LessonDetail/ Dictation/ Shadowing/ Stats/)
│                   #   Account/ Notifications/
├── Domain/         # Models/ (SwiftData @Model + Codable thuần) + Scoring/ — không phụ thuộc UI
├── Data/           # Repositories/ APIClients/ Persistence/ Catalogs/
├── Platform/       # Speech*, Audio*, AuthService, EntitlementStore, NotificationService (iOS/Firebase-specific)
└── Shared/Views/   # CardBackgroundModifier, ReadableWidthModifier, FlowLayout, VocabAddButton
```

Quy ước:
- **DI**: [AppDependencies.swift](ToeicHelper/App/AppDependencies.swift) (`@MainActor final class`) sở hữu apiClient, repositories, translator, speech, các store; có factory (`makeShadowingEngine(isPremium:)`...). Truyền qua `@Entry var deps` trong `EnvironmentValues` + `.environmentObject()` cho store cần observe (Auth/Entitlement/Progress/ListeningStore). View **không** gọi `.shared` trực tiếp — chỉ `AuthService`/`EntitlementStore`/`NotificationService`/`SpeechService` còn `.shared` (lifecycle global thật) và container tham chiếu cùng instance.
- **ViewModel mới**: `@Observable @MainActor final class <Feature><Screen>ViewModel`, view giữ bằng `@State`, dependency inject qua init (mẫu `DictationSessionViewModel`, `PracticeTestViewModel`, `NotepadViewModel`). Các `ObservableObject` cũ vẫn sống chung, không ép chuyển — `ShadowingEngine` là mẫu tốt về inject-qua-init nhưng bản thân vẫn là `ObservableObject`.
- **Repository**: protocol danh từ (`ListeningRepository`, `VocabularyRepository`, `FlashCardRepository`...) trong [Data/Repositories/](ToeicHelper/Data/Repositories/), impl `Live*`/`SwiftData*`, mock `Mock*` cho test. Không đổi format persist (giữ tên file + schema JSON cũ).
- **View không gọi `modelContext.insert/delete/save`** — mọi thao tác store đi qua repository (`FlashCardRepository.createSet(...)`, `.save()`...). View vẫn được sửa thuộc tính trên `@Model` (đó là cách SwiftData hoạt động); thứ phải gom về repo là thao tác trên `ModelContext`.

- **Entry**: [ToeicHelperApp.swift](ToeicHelper/App/ToeicHelperApp.swift) — đăng ký `modelContainer` cho `Vocabulary`, `FlashCard`, `StudySet`; cấu hình Firebase, deep link router; dựng `AppDependencies.live()`.
- **Root UI**: [ContentView.swift](ToeicHelper/App/ContentView.swift) — 5 tab (`AppTab`): Notepad | Từ vựng | Flash Cards | Luyện nghe | Tài khoản.
  - macOS: sidebar `List(selection:)`; iOS: `TabView`. iPad/macOS có layout riêng.
- **Models** (SwiftData `@Model`, trong `Domain/Models/`):
  - [Vocabulary.swift](ToeicHelper/Domain/Models/Vocabulary.swift) — từ vựng người dùng lưu (english, vietnamese, phonetic, apiTranslation, createdAt)
  - [FlashCard.swift](ToeicHelper/Domain/Models/FlashCard.swift) — thẻ học có SRS (level 0–5, nextReviewDate, correct/wrongCount, isFromBuiltIn)
  - [StudySet.swift](ToeicHelper/Domain/Models/StudySet.swift) — bộ thẻ (cascade tới cards, `ownerUserID` theo uid Firebase, `reviewIntervals` riêng từng bộ)
- **Models thường (Codable, không SwiftData)**: `ListeningTopic`, `ListeningLesson`, `ListeningLessonDetail` (sentences, speakers, vocab), `ShadowingResult`, `NotificationItem`. Lưu ý: **lesson id là String** end-to-end.

## Tính năng

### 1. Notepad — tra cứu & lưu từ
[NotepadView.swift](ToeicHelper/Features/Notepad/Views/NotepadView.swift)
- Nhập từ tiếng Anh → tra nghĩa tiếng Việt qua MyMemory API + phiên âm IPA qua dictionaryapi.dev
- Phát âm bằng `AVSpeechSynthesizer` ([SpeechService.swift](ToeicHelper/Platform/SpeechService.swift))
- Cho phép sửa nghĩa thủ công trước khi lưu vào SwiftData

### 2. Danh sách từ vựng
[ContentView.swift](ToeicHelper/App/ContentView.swift) + [VocabularyRowView.swift](ToeicHelper/Features/Vocabulary/Views/VocabularyRowView.swift)
- Tìm kiếm theo english/vietnamese; lọc theo ngày (hôm nay/tuần/tháng/date range); xoá bằng swipe

### 3. Flash Cards với SRS + Study Sets
[StudySetListView.swift](ToeicHelper/Features/FlashCards/Views/StudySetListView.swift) → [StudySetDetailView.swift](ToeicHelper/Features/FlashCards/Views/StudySetDetailView.swift) → [StudySessionView.swift](ToeicHelper/Features/FlashCards/Views/StudySessionView.swift) + [FlashCardView.swift](ToeicHelper/Features/FlashCards/Views/FlashCardView.swift)
- Thẻ tổ chức theo bộ (`StudySet`); bộ dựng sẵn từ [StudySetCatalog.swift](ToeicHelper/Data/Catalogs/StudySetCatalog.swift) / [ToeicVocabularyData.swift](ToeicHelper/Data/Catalogs/ToeicVocabularyData.swift)
- SRS intervals khi đúng: 1h → 6h → 1d → 3d → 7d → 14d (level 0–5); sai: hạ level, ôn lại sau 5 phút; có thể tuỳ chỉnh interval per-set ([StudySetIntervalSettingsView.swift](ToeicHelper/Features/FlashCards/Views/StudySetIntervalSettingsView.swift))
- Phiên học build bằng [StudySessionBuilder.swift](ToeicHelper/Domain/Scoring/StudySessionBuilder.swift); practice test trong [PracticeTestView.swift](ToeicHelper/Features/FlashCards/PracticeTest/PracticeTestView.swift)

### 4. Import từ tài liệu
[DocumentImportView.swift](ToeicHelper/Features/FlashCards/Views/DocumentImportView.swift) + [DocumentExtractor.swift](ToeicHelper/Features/FlashCards/Import/DocumentExtractor.swift) + [VocabularyDetector.swift](ToeicHelper/Features/FlashCards/Import/VocabularyDetector.swift)
- Vào từ toolbar "Thêm" của [StudySetListView.swift](ToeicHelper/Features/FlashCards/Views/StudySetListView.swift) → "Import từ tài liệu"
- Hỗ trợ PDF, DOCX, TXT; `NaturalLanguage` tokenize + lemmatize, lọc stop words; tra nghĩa hàng loạt và tạo flashcards
- Từ import xong gom vào một `StudySet` đặt theo tên file — **phải gắn `studySet` ngay lúc insert**, thẻ mồ côi sẽ bị `migrateOrphanCards()` quét vào bộ gắn nhãn "bộ cũ"

### 5. Luyện nghe (Listening)
[ListeningHomeView.swift](ToeicHelper/Features/Listening/Home/ListeningHomeView.swift) → [ListeningLessonListView.swift](ToeicHelper/Features/Listening/LessonList/ListeningLessonListView.swift) → [ListeningLessonDetailView.swift](ToeicHelper/Features/Listening/LessonDetail/ListeningLessonDetailView.swift)
- Nội dung từ backend Go riêng (repo `~/tts_dataset`: script JSON → Google TTS → audio trên R2 `audio.zipmaster.cc` → Postgres)
- Mỗi bài có 3 mode (segmented picker): **Nghe** (phát theo câu, transcript, vocab → thêm vào flashcard), **Chép chính tả** (chấm bằng [DictationScorer.swift](ToeicHelper/Domain/Scoring/DictationScorer.swift), LCS), **Shadowing** (bên dưới)
- Offline: sample lessons dựng sẵn ([ListeningTopicCatalog.swift](ToeicHelper/Features/Listening/ListeningTopicCatalog.swift)), cache audio LRU ([ListeningCache.swift](ToeicHelper/Data/Persistence/ListeningCache.swift))
- Tiến trình & stats sync backend qua `/api/v1/me/*` ([ProgressStore.swift](ToeicHelper/Data/Repositories/ProgressStore.swift), [ListeningStatsView.swift](ToeicHelper/Features/Listening/Stats/ListeningStatsView.swift))

### 6. Shadowing (chỉ iOS)
Chu trình mỗi câu: nghe bản gốc → ghi âm đọc theo → chấm điểm → xem lại → câu kế (hoặc auto-advance). Kết thúc có tổng kết + "luyện lại câu yếu" (<60%).
- [ShadowingEngine.swift](ToeicHelper/Features/Listening/Shadowing/ShadowingEngine.swift) — state machine `idle → listening → recording → scoring → review → finished`
- [SpeechRecognitionService.swift](ToeicHelper/Platform/SpeechRecognitionService.swift) — `AVAudioEngine` ghi `.caf` + `SFSpeechRecognizer` (en-US, on-device nếu được), silence timeout, mic level; [ShadowingAudioSession.swift](ToeicHelper/Platform/ShadowingAudioSession.swift) chuyển `.playAndRecord` ↔ `.playback`
- Chấm điểm qua protocol [PronunciationScoring.swift](ToeicHelper/Domain/Scoring/PronunciationScoring.swift): free = `LocalMatchScorer` (LCS trên transcript); premium = [AzurePronunciationScorer.swift](ToeicHelper/Data/APIClients/AzurePronunciationScorer.swift) gửi WAV lên backend proxy `POST /api/v1/me/pronunciation/assess` (contract: [docs/pronunciation-api-contract.md](docs/pronunciation-api-contract.md); backend đã triển khai ở `~/toeic-server`, chỉ bật khi cấu hình `AZURE_SPEECH_KEY`/`AZURE_SPEECH_REGION`) — **mọi lỗi đều fallback êm về LCS**
- Kết quả persist per-lesson: [ShadowingResultsStore.swift](ToeicHelper/Data/Persistence/ShadowingResultsStore.swift) (giữ best score, JSON trong Application Support)

### 7. Tài khoản, Premium, Notifications
- **Auth**: [AuthService.swift](ToeicHelper/Platform/AuthService.swift) — Firebase, đăng nhập ẩn danh tự động rồi link Apple/Google giữ nguyên uid; xoá tài khoản in-app ([AccountView.swift](ToeicHelper/Features/Account/Views/AccountView.swift))
- **Premium**: [EntitlementStore.swift](ToeicHelper/Platform/EntitlementStore.swift) — StoreKit 2, subscription group "Premium" (`com.lazypanda.toeichelper.premium.monthly|yearly`); [PaywallView.swift](ToeicHelper/Features/Account/Views/PaywallView.swift)
- **Notifications**: [NotificationService.swift](ToeicHelper/Platform/NotificationService.swift) + [NotificationAPIClient.swift](ToeicHelper/Data/APIClients/NotificationAPIClient.swift), UI trong [NotificationCenterView.swift](ToeicHelper/Features/Notifications/Views/NotificationCenterView.swift)

## Backend & cấu hình

- Base URL qua [APIConfig.swift](ToeicHelper/Data/APIClients/APIConfig.swift): DEBUG → `http://localhost:8080`, RELEASE → `https://toeic-api.zipmaster.cc`; override runtime bằng `UserDefaults["listeningAPIBaseURL"]`.
- [ListeningAPIClient.swift](ToeicHelper/Data/APIClients/ListeningAPIClient.swift): `/api/v1/topics`, `/api/v1/lessons`, `/api/v1/me/{progress,activity,stats}` — endpoint `/me/*` cần header `Authorization: Bearer <Firebase ID token>`.

## Services chính

| Service | Vai trò |
|---|---|
| `TranslationService` | MyMemory API (vi) + dictionaryapi.dev (IPA) |
| `SpeechService` | `AVSpeechSynthesizer` (en-US) |
| `DocumentExtractor` / `VocabularyDetector` | PDFKit + DOCX/TXT parsing; NLP tokenize/lemmatize |
| `ListeningStore` / `ListeningAudioPlayer` / `ListeningCache` | Danh mục bài nghe, phát audio, cache LRU |
| `DictationScorer` | So khớp LCS (dùng chung cho chép chính tả & shadowing free) |
| `ShadowingEngine` + `SpeechRecognitionService` + `PronunciationScoring` | Chu trình shadowing (mục 6) |
| `AuthService` / `EntitlementStore` / `ProgressStore` | Auth Firebase, premium StoreKit 2, tiến trình học |

## Tests

Swift Testing, chạy bằng `xcodebuild test -scheme ToeicHelper -destination 'platform=iOS Simulator,name=iPhone 17'`.

- **Trích xuất tài liệu**: [DocumentExtractorTests.swift](ToeicHelperTests/DocumentExtractorTests.swift), [RealPDFTests.swift](ToeicHelperTests/RealPDFTests.swift)
- **Chấm điểm**: [DictationScorerNearMissTests.swift](ToeicHelperTests/DictationScorerNearMissTests.swift), [LocalMatchScorerTests.swift](ToeicHelperTests/LocalMatchScorerTests.swift), [ScorerFactoryTests.swift](ToeicHelperTests/ScorerFactoryTests.swift) (chọn scorer theo entitlement), [StudySessionBuilderTests.swift](ToeicHelperTests/StudySessionBuilderTests.swift)
- **ViewModel**: [DictationSessionViewModelTests.swift](ToeicHelperTests/DictationSessionViewModelTests.swift), [PracticeTestViewModelTests.swift](ToeicHelperTests/PracticeTestViewModelTests.swift), [NotepadViewModelTests.swift](ToeicHelperTests/NotepadViewModelTests.swift), [VocabularyListViewModelTests.swift](ToeicHelperTests/VocabularyListViewModelTests.swift)
- **Repository / data-layer**: [FlashCardRepositoryTests.swift](ToeicHelperTests/FlashCardRepositoryTests.swift) (in-memory ModelContainer), [ListeningStoreTests.swift](ToeicHelperTests/ListeningStoreTests.swift) (cache-then-network + offline fallback), [ProgressStoreTests.swift](ToeicHelperTests/ProgressStoreTests.swift) (offline queue/flush/merge)
- **Persistence**: [JSONFileStoreTests.swift](ToeicHelperTests/JSONFileStoreTests.swift), [DictationResultsStoreTests.swift](ToeicHelperTests/DictationResultsStoreTests.swift), [ShadowingResultsStoreTests.swift](ToeicHelperTests/ShadowingResultsStoreTests.swift), [PracticeTestHistoryStoreTests.swift](ToeicHelperTests/PracticeTestHistoryStoreTests.swift) — mock/inject `fileURL`, giữ nguyên schema JSON cũ

## Quy ước UI (quan trọng)

Tất cả UI phải tuân theo **Apple HIG**: dùng `.toolbar{}`, `NavigationStack`, `Menu`, native SwiftUI patterns, semantic fonts. Tránh component tự vẽ thay cho widget hệ thống. Dùng chung `.cardBackground()` ([CardBackgroundModifier.swift](ToeicHelper/Shared/Views/CardBackgroundModifier.swift)) và `.readableWidth()` cho layout.

## Ngôn ngữ

Toàn bộ chuỗi UI hiển thị bằng **tiếng Việt**.
