# ToeicHelper

Ứng dụng SwiftUI đa nền tảng (iOS + macOS) hỗ trợ học TOEIC bằng tiếng Việt: từ vựng (SwiftData + SRS) và luyện nghe (backend riêng). Có auth Firebase, premium qua StoreKit 2, notifications.

## Kiến trúc

- **Entry**: [ToeicHelperApp.swift](ToeicHelper/ToeicHelperApp.swift) — đăng ký `modelContainer` cho `Vocabulary`, `FlashCard`, `StudySet`; cấu hình Firebase, deep link router.
- **Root UI**: [ContentView.swift](ToeicHelper/ContentView.swift) — 5 tab (`AppTab`): Notepad | Từ vựng | Flash Cards | Luyện nghe | Tài khoản.
  - macOS: sidebar `List(selection:)`; iOS: `TabView`. iPad/macOS có layout riêng.
- **Models** (SwiftData `@Model`):
  - [Vocabulary.swift](ToeicHelper/Models/Vocabulary.swift) — từ vựng người dùng lưu (english, vietnamese, phonetic, apiTranslation, createdAt)
  - [FlashCard.swift](ToeicHelper/Models/FlashCard.swift) — thẻ học có SRS (level 0–5, nextReviewDate, correct/wrongCount, isFromBuiltIn)
  - [StudySet.swift](ToeicHelper/Models/StudySet.swift) — bộ thẻ (cascade tới cards, `ownerUserID` theo uid Firebase, `reviewIntervals` riêng từng bộ)
- **Models thường (Codable, không SwiftData)**: `ListeningTopic`, `ListeningLesson`, `ListeningLessonDetail` (sentences, speakers, vocab), `ShadowingResult`, `NotificationItem`. Lưu ý: **lesson id là String** end-to-end.

## Tính năng

### 1. Notepad — tra cứu & lưu từ
[AddVocabularyView.swift](ToeicHelper/Views/AddVocabularyView.swift) (`NotepadView`)
- Nhập từ tiếng Anh → tra nghĩa tiếng Việt qua MyMemory API + phiên âm IPA qua dictionaryapi.dev
- Phát âm bằng `AVSpeechSynthesizer` ([SpeechService.swift](ToeicHelper/Services/SpeechService.swift))
- Cho phép sửa nghĩa thủ công trước khi lưu vào SwiftData

### 2. Danh sách từ vựng
[ContentView.swift](ToeicHelper/ContentView.swift) + [VocabularyRowView.swift](ToeicHelper/Views/VocabularyRowView.swift)
- Tìm kiếm theo english/vietnamese; lọc theo ngày (hôm nay/tuần/tháng/date range); xoá bằng swipe

### 3. Flash Cards với SRS + Study Sets
[StudySetListView.swift](ToeicHelper/Views/StudySetListView.swift) → [StudySetDetailView.swift](ToeicHelper/Views/StudySetDetailView.swift) → [StudySessionView.swift](ToeicHelper/Views/StudySessionView.swift) + [FlashCardView.swift](ToeicHelper/Views/FlashCardView.swift)
- Thẻ tổ chức theo bộ (`StudySet`); bộ dựng sẵn từ [StudySetCatalog.swift](ToeicHelper/Data/StudySetCatalog.swift) / [ToeicVocabularyData.swift](ToeicHelper/Data/ToeicVocabularyData.swift)
- SRS intervals khi đúng: 1h → 6h → 1d → 3d → 7d → 14d (level 0–5); sai: hạ level, ôn lại sau 5 phút; có thể tuỳ chỉnh interval per-set ([StudySetIntervalSettingsView.swift](ToeicHelper/Views/StudySetIntervalSettingsView.swift))
- Phiên học build bằng [StudySessionBuilder.swift](ToeicHelper/Services/StudySessionBuilder.swift); practice test trong [PracticeTestView.swift](ToeicHelper/Views/PracticeTestView.swift)

### 4. Import từ tài liệu
[DocumentImportView.swift](ToeicHelper/Views/DocumentImportView.swift) + [DocumentExtractor.swift](ToeicHelper/Services/DocumentExtractor.swift) + [VocabularyDetector.swift](ToeicHelper/Services/VocabularyDetector.swift)
- Hỗ trợ PDF, DOCX, TXT; `NaturalLanguage` tokenize + lemmatize, lọc stop words; tra nghĩa hàng loạt và tạo flashcards

### 5. Luyện nghe (Listening)
[ListeningHomeView.swift](ToeicHelper/Views/ListeningHomeView.swift) → [ListeningLessonListView.swift](ToeicHelper/Views/ListeningLessonListView.swift) → [ListeningLessonDetailView.swift](ToeicHelper/Views/ListeningLessonDetailView.swift)
- Nội dung từ backend Go riêng (repo `~/tts_dataset`: script JSON → Google TTS → audio trên R2 `audio.zipmaster.cc` → Postgres)
- Mỗi bài có 3 mode (segmented picker): **Nghe** (phát theo câu, transcript, vocab → thêm vào flashcard), **Chép chính tả** (chấm bằng [DictationScorer.swift](ToeicHelper/Services/DictationScorer.swift), LCS), **Shadowing** (bên dưới)
- Offline: sample lessons dựng sẵn ([ListeningTopicCatalog.swift](ToeicHelper/Data/ListeningTopicCatalog.swift)), cache audio LRU ([ListeningCache.swift](ToeicHelper/Services/ListeningCache.swift))
- Tiến trình & stats sync backend qua `/api/v1/me/*` ([ProgressStore.swift](ToeicHelper/Services/ProgressStore.swift), [ListeningStatsView.swift](ToeicHelper/Views/ListeningStatsView.swift))

### 6. Shadowing (chỉ iOS)
Chu trình mỗi câu: nghe bản gốc → ghi âm đọc theo → chấm điểm → xem lại → câu kế (hoặc auto-advance). Kết thúc có tổng kết + "luyện lại câu yếu" (<60%).
- [ShadowingEngine.swift](ToeicHelper/Services/ShadowingEngine.swift) — state machine `idle → listening → recording → scoring → review → finished`
- [SpeechRecognitionService.swift](ToeicHelper/Services/SpeechRecognitionService.swift) — `AVAudioEngine` ghi `.caf` + `SFSpeechRecognizer` (en-US, on-device nếu được), silence timeout, mic level; [ShadowingAudioSession.swift](ToeicHelper/Services/ShadowingAudioSession.swift) chuyển `.playAndRecord` ↔ `.playback`
- Chấm điểm qua protocol [PronunciationScoring.swift](ToeicHelper/Services/PronunciationScoring.swift): free = `LocalMatchScorer` (LCS trên transcript); premium = [AzurePronunciationScorer.swift](ToeicHelper/Services/AzurePronunciationScorer.swift) gửi WAV lên backend proxy (contract: [docs/pronunciation-api-contract.md](docs/pronunciation-api-contract.md), backend chưa triển khai) — **mọi lỗi đều fallback êm về LCS**
- Kết quả persist per-lesson: [ShadowingResultsStore.swift](ToeicHelper/Services/ShadowingResultsStore.swift) (giữ best score, JSON trong Application Support)

### 7. Tài khoản, Premium, Notifications
- **Auth**: [AuthService.swift](ToeicHelper/Services/AuthService.swift) — Firebase, đăng nhập ẩn danh tự động rồi link Apple/Google giữ nguyên uid; xoá tài khoản in-app ([AccountView.swift](ToeicHelper/Views/AccountView.swift))
- **Premium**: [EntitlementStore.swift](ToeicHelper/Services/EntitlementStore.swift) — StoreKit 2, subscription group "Premium" (`com.lazypanda.toeichelper.premium.monthly|yearly`); [PaywallView.swift](ToeicHelper/Views/PaywallView.swift)
- **Notifications**: [NotificationService.swift](ToeicHelper/Services/NotificationService.swift) + [NotificationAPIClient.swift](ToeicHelper/Services/NotificationAPIClient.swift), UI trong [NotificationCenterView.swift](ToeicHelper/Views/NotificationCenterView.swift)

## Backend & cấu hình

- Base URL qua [APIConfig.swift](ToeicHelper/Services/APIConfig.swift): DEBUG → `http://localhost:8080`, RELEASE → `https://toeic-api.zipmaster.cc`; override runtime bằng `UserDefaults["listeningAPIBaseURL"]`.
- [ListeningAPIClient.swift](ToeicHelper/Services/ListeningAPIClient.swift): `/api/v1/topics`, `/api/v1/lessons`, `/api/v1/me/{progress,activity,stats}` — endpoint `/me/*` cần header `Authorization: Bearer <Firebase ID token>`.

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

- [DocumentExtractorTests.swift](ToeicHelperTests/DocumentExtractorTests.swift), [RealPDFTests.swift](ToeicHelperTests/RealPDFTests.swift) — trích xuất tài liệu
- [LocalMatchScorerTests.swift](ToeicHelperTests/LocalMatchScorerTests.swift), [ShadowingResultsStoreTests.swift](ToeicHelperTests/ShadowingResultsStoreTests.swift) — chấm điểm & lưu kết quả shadowing
- [StudySessionBuilderTests.swift](ToeicHelperTests/StudySessionBuilderTests.swift) — build phiên học

## Quy ước UI (quan trọng)

Tất cả UI phải tuân theo **Apple HIG**: dùng `.toolbar{}`, `NavigationStack`, `Menu`, native SwiftUI patterns, semantic fonts. Tránh component tự vẽ thay cho widget hệ thống. Dùng chung `.cardBackground()` ([CardBackgroundModifier.swift](ToeicHelper/Views/CardBackgroundModifier.swift)) và `.readableWidth()` cho layout.

## Ngôn ngữ

Toàn bộ chuỗi UI hiển thị bằng **tiếng Việt**.
