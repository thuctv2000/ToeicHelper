# ToeicHelper

Ứng dụng SwiftUI đa nền tảng (iOS + macOS) hỗ trợ học từ vựng TOEIC bằng tiếng Việt. Lưu trữ bằng SwiftData.

## Kiến trúc

- **Entry**: [ToeicHelperApp.swift](ToeicHelper/ToeicHelperApp.swift) — đăng ký `modelContainer` cho `Vocabulary` và `FlashCard`.
- **Root UI**: [ContentView.swift](ToeicHelper/ContentView.swift) — chia layout theo platform:
  - macOS: `HSplitView` 3 cột (Notepad | Danh sách từ | Flash Cards)
  - iOS: `TabView` 3 tab tương ứng
- **Models** (SwiftData `@Model`):
  - [Vocabulary.swift](ToeicHelper/Models/Vocabulary.swift) — từ vựng người dùng lưu (english, vietnamese, phonetic, apiTranslation, createdAt)
  - [FlashCard.swift](ToeicHelper/Models/FlashCard.swift) — thẻ học có SRS (level 0–5, nextReviewDate, correct/wrongCount, isFromBuiltIn)

## Tính năng đã có

### 1. Notepad — tra cứu & lưu từ
[AddVocabularyView.swift](ToeicHelper/Views/AddVocabularyView.swift) (`NotepadView`)
- Nhập từ tiếng Anh → tra nghĩa tiếng Việt qua MyMemory API + phiên âm IPA qua dictionaryapi.dev
- Phát âm bằng `AVSpeechSynthesizer` ([SpeechService.swift](ToeicHelper/Services/SpeechService.swift))
- Cho phép sửa nghĩa thủ công trước khi lưu vào SwiftData

### 2. Danh sách từ vựng
[ContentView.swift](ToeicHelper/ContentView.swift) + [VocabularyRowView.swift](ToeicHelper/Views/VocabularyRowView.swift)
- Tìm kiếm theo english/vietnamese
- Lọc theo ngày: Tất cả / Hôm nay / Hôm qua / Tuần này / Tháng này / Tuỳ chọn (date range)
- Hiển thị tổng số từ, xoá bằng swipe

### 3. Flash Cards với SRS
[FlashCardDeckView.swift](ToeicHelper/Views/FlashCardDeckView.swift) + [FlashCardView.swift](ToeicHelper/Views/FlashCardView.swift)
- 4 chế độ học: Cần ôn / Tất cả / Từ mới / Từ khó
- Lọc theo category, hiển thị due count & mastered count
- SRS intervals khi đúng: 1h → 6h → 1d → 3d → 7d → 14d (level 0–5)
- Khi sai: hạ level và lên lịch ôn lại sau 5 phút
- Dữ liệu TOEIC dựng sẵn từ [ToeicVocabularyData.swift](ToeicHelper/Data/ToeicVocabularyData.swift) (`isFromBuiltIn = true`)

### 4. Import từ tài liệu
[DocumentImportView.swift](ToeicHelper/Views/DocumentImportView.swift) + [DocumentExtractor.swift](ToeicHelper/Services/DocumentExtractor.swift) + [VocabularyDetector.swift](ToeicHelper/Services/VocabularyDetector.swift)
- Hỗ trợ PDF, DOCX, TXT
- Dùng `NaturalLanguage` framework để tokenize + lemmatize, lọc stop words
- Tự động tra nghĩa hàng loạt và tạo flashcards

## Services

| Service | Vai trò |
|---|---|
| `TranslationService` | MyMemory API (vi) + dictionaryapi.dev (IPA) |
| `SpeechService` | `AVSpeechSynthesizer` (en-US) |
| `DocumentExtractor` | PDFKit + DOCX/TXT parsing |
| `VocabularyDetector` | NLP tokenize/lemmatize |

## Tests

- [DocumentExtractorTests.swift](ToeicHelperTests/DocumentExtractorTests.swift), [RealPDFTests.swift](ToeicHelperTests/RealPDFTests.swift) — kiểm thử trích xuất tài liệu

## Quy ước UI (quan trọng)

Tất cả UI phải tuân theo **Apple HIG**: dùng `.toolbar{}`, `NavigationStack`, `Menu`, native SwiftUI patterns. Tránh component tự vẽ thay cho widget hệ thống.

## Ngôn ngữ

Toàn bộ chuỗi UI hiển thị bằng **tiếng Việt**.
