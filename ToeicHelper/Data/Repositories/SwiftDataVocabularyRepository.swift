import Foundation
import SwiftData

/// Trừu tượng hoá thao tác SwiftData trên `Vocabulary` (từ người dùng lưu ở Notepad).
/// View/ViewModel làm việc qua protocol này thay vì gọi `modelContext` trực tiếp,
/// nhờ vậy nghiệp vụ (thêm/ trùng/ xoá) test được trên in-memory container.
@MainActor
protocol VocabularyRepository {
    /// Tất cả từ đã lưu, mới nhất trước.
    func all() -> [Vocabulary]
    /// Đã có từ tiếng Anh này chưa (so khớp không phân biệt hoa/thường, đã trim).
    func exists(english: String) -> Bool
    /// Thêm một từ mới (chưa lưu store — SwiftData autosave). Trả về đối tượng vừa tạo.
    @discardableResult
    func add(english: String, vietnamese: String, phonetic: String, apiTranslation: String) -> Vocabulary
    /// Xoá một từ.
    func delete(_ vocab: Vocabulary)
}

@MainActor
final class SwiftDataVocabularyRepository: VocabularyRepository {
    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    func all() -> [Vocabulary] {
        let descriptor = FetchDescriptor<Vocabulary>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        return (try? modelContext.fetch(descriptor)) ?? []
    }

    func exists(english: String) -> Bool {
        let word = english.trimmingCharacters(in: .whitespaces).lowercased()
        guard !word.isEmpty else { return false }
        let descriptor = FetchDescriptor<Vocabulary>()
        let existing = (try? modelContext.fetch(descriptor)) ?? []
        return existing.contains {
            $0.english.trimmingCharacters(in: .whitespaces).lowercased() == word
        }
    }

    @discardableResult
    func add(english: String, vietnamese: String, phonetic: String, apiTranslation: String) -> Vocabulary {
        let vocab = Vocabulary(
            english: english.trimmingCharacters(in: .whitespaces),
            vietnamese: vietnamese.trimmingCharacters(in: .whitespaces),
            phonetic: phonetic,
            apiTranslation: apiTranslation
        )
        modelContext.insert(vocab)
        return vocab
    }

    func delete(_ vocab: Vocabulary) {
        modelContext.delete(vocab)
    }
}
