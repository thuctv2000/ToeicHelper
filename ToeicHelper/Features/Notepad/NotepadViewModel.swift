import Foundation

/// Nguồn tra nghĩa/phiên âm cho Notepad. Rút protocol mỏng để test `NotepadViewModel`
/// bằng translator giả mà không đụng `TranslationService`.
protocol NotepadTranslating: Sendable {
    func translate(word: String) async throws -> String
    func fetchPhonetic(word: String) async throws -> String
}

extension TranslationService: NotepadTranslating {}

/// ViewModel cho màn Notepad: tra nghĩa (qua translator inject) + lưu từ / lưu kèm Flashcard
/// (qua repository). View chỉ bind field và gọi hành động.
@MainActor
@Observable
final class NotepadViewModel {
    var english = ""
    var vietnamese = ""
    var phonetic = ""
    var apiTranslation = ""
    var isLoading = false
    var errorMessage: String?
    var savedMessage: String?
    var duplicateMessage: String?

    private let translator: any NotepadTranslating
    /// Repos cần `ModelContext` (chỉ có ở environment), nên inject sau init qua `configure`.
    private var vocabRepository: (any VocabularyRepository)?
    private var flashCardRepository: (any FlashCardRepository)?

    private var clearTask: Task<Void, Never>?

    var canSave: Bool {
        !english.trimmingCharacters(in: .whitespaces).isEmpty
            && !vietnamese.trimmingCharacters(in: .whitespaces).isEmpty
    }

    init(translator: any NotepadTranslating) {
        self.translator = translator
    }

    /// Gắn repository (dựng từ `modelContext` ở view). Gọi trong `onAppear`.
    func configure(vocabRepository: any VocabularyRepository, flashCardRepository: any FlashCardRepository) {
        self.vocabRepository = vocabRepository
        self.flashCardRepository = flashCardRepository
    }

    /// Tra nghĩa tiếng Việt + phiên âm IPA song song.
    func lookup() async {
        isLoading = true
        errorMessage = nil
        savedMessage = nil
        duplicateMessage = nil
        let word = english.trimmingCharacters(in: .whitespaces)

        async let translationResult = translator.translate(word: word)
        async let phoneticResult = translator.fetchPhonetic(word: word)

        do {
            let translation = try await translationResult
            apiTranslation = translation
            if vietnamese.isEmpty {
                vietnamese = translation
            }
        } catch {
            errorMessage = "Lỗi dịch: \(error.localizedDescription)"
        }

        do {
            phonetic = try await phoneticResult
        } catch {
            // Không tìm thấy phiên âm không phải lỗi nghiêm trọng.
        }

        isLoading = false
    }

    /// Lưu từ vào danh sách từ vựng. Trả về `true` nếu đã lưu.
    @discardableResult
    func save() -> Bool {
        guard let vocabRepository, !isDuplicate() else { return false }
        let saved = english.trimmingCharacters(in: .whitespaces)
        vocabRepository.add(
            english: english,
            vietnamese: vietnamese,
            phonetic: phonetic,
            apiTranslation: apiTranslation
        )
        showSaved("Đã lưu '\(saved)'")
        return true
    }

    /// Lưu từ + tạo Flashcard trong bộ "Từ Notepad". Trả về `true` nếu đã lưu.
    @discardableResult
    func saveWithFlashcard() -> Bool {
        guard let vocabRepository, let flashCardRepository, !isDuplicate() else { return false }
        let trimmedEnglish = english.trimmingCharacters(in: .whitespaces)
        let trimmedVietnamese = vietnamese.trimmingCharacters(in: .whitespaces)

        vocabRepository.add(
            english: english,
            vietnamese: vietnamese,
            phonetic: phonetic,
            apiTranslation: apiTranslation
        )
        flashCardRepository.addCard(
            english: trimmedEnglish,
            vietnamese: trimmedVietnamese,
            phonetic: phonetic,
            to: .notepad
        )
        showSaved("Đã lưu '\(trimmedEnglish)' + Flashcard")
        return true
    }

    func clearAll() {
        clearTask?.cancel()
        english = ""
        vietnamese = ""
        phonetic = ""
        apiTranslation = ""
        errorMessage = nil
        savedMessage = nil
        duplicateMessage = nil
    }

    /// Trùng theo english (không phân biệt hoa/thường, đã trim). Trùng thì hiện thông báo, chặn lưu.
    private func isDuplicate() -> Bool {
        guard let vocabRepository else { return false }
        guard vocabRepository.exists(english: english) else {
            duplicateMessage = nil
            return false
        }
        duplicateMessage = "Đã có từ này"
        return true
    }

    private func showSaved(_ message: String) {
        savedMessage = message
        clearTask?.cancel()
        clearTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            self?.clearAll()
        }
    }
}
