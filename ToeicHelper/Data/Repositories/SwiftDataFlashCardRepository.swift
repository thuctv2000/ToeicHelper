import Foundation
import SwiftData

/// Một "bộ gom từ tự động" cố định tên — để tìm-hoặc-tạo cùng một bộ giữa các phiên học.
/// Gói (name, detail, iconName) vào một chỗ để call-site khỏi lặp lại chuỗi.
enum FlashCardCollection {
    /// Bộ chứa từ lưu kèm Flashcard từ Notepad.
    case notepad
    /// Bộ chứa từ vựng gom được khi luyện nghe.
    case listening

    var name: String {
        switch self {
        case .notepad: return "Từ Notepad"
        case .listening: return "Từ vựng luyện nghe"
        }
    }

    var detail: String {
        switch self {
        case .notepad: return "Từ vựng lưu từ Notepad"
        case .listening: return "Từ vựng gom từ các bài luyện nghe"
        }
    }

    var iconName: String {
        switch self {
        case .notepad: return "note.text"
        case .listening: return "headphones"
        }
    }
}

/// Trừu tượng hoá thao tác SwiftData trên `StudySet` + `FlashCard`. Hợp nhất logic trước đây nằm
/// rải rác ở `NotepadFlashcardHelper` và `VocabFlashcardHelper`: tìm-hoặc-tạo bộ gom tự động,
/// thêm thẻ có khử trùng, cùng CRUD bộ (xoá / đổi tên). Nhờ đó nghiệp vụ test được trên
/// in-memory `ModelContainer`.
/// Thẻ cần tạo, trước khi được gắn vào bộ. Gói lại để call-site khỏi tự dựng `FlashCard`
/// rồi tự `insert` — việc chạm `ModelContext` thuộc về repository.
struct NewFlashCard {
    let english: String
    let vietnamese: String
    var phonetic: String = ""
    var category: String = ""
    var example: String = ""
    var isFromBuiltIn: Bool = false
}

@MainActor
protocol FlashCardRepository {
    /// Tìm bộ gom tự động theo tên cố định, tạo mới nếu chưa có (chưa lưu store — SwiftData autosave).
    @discardableResult
    func findOrCreateSet(_ collection: FlashCardCollection) -> StudySet
    /// Tạo một bộ do người dùng đặt tên, kèm thẻ ban đầu. Khác `findOrCreateSet`: bộ này
    /// không có tên cố định nên **luôn tạo mới**, kể cả khi trùng tên bộ đã có.
    /// `ownerUserID` do repository gán, call-site không cần biết.
    @discardableResult
    func createSet(name: String, detail: String, iconName: String, cards: [NewFlashCard]) -> StudySet
    /// Tạo bộ mới rồi nhận nuôi các thẻ **đã tồn tại** (dùng cho di trú thẻ mồ côi:
    /// thẻ có từ trước khi app có khái niệm StudySet).
    @discardableResult
    func createSet(name: String, detail: String, iconName: String, adopting cards: [FlashCard]) -> StudySet
    /// Bộ gom `collection` đã chứa từ tiếng Anh này chưa (không phân biệt hoa/thường).
    func contains(english: String, in collection: FlashCardCollection) -> Bool
    /// Thêm một thẻ vào bộ gom `collection`, bỏ qua nếu đã có từ đó. Trả về `true` nếu thực sự thêm.
    @discardableResult
    func addCard(english: String, vietnamese: String, phonetic: String, to collection: FlashCardCollection) -> Bool
    /// Thêm nhiều thẻ (mỗi phần tử là english/vietnamese/phonetic) vào bộ gom, khử trùng theo english.
    func addCards(_ cards: [(english: String, vietnamese: String, phonetic: String, example: String)], to collection: FlashCardCollection)
    /// Xoá một bộ (cascade tới thẻ).
    func delete(_ set: StudySet)
    /// Đổi tên một bộ rồi lưu.
    func rename(_ set: StudySet, to newName: String)
    /// Ghi các thay đổi đang chờ.
    func save()
}

@MainActor
final class SwiftDataFlashCardRepository: FlashCardRepository {
    private let modelContext: ModelContext
    /// uid Firebase của user hiện tại, dùng làm `ownerUserID` khi tạo bộ mới.
    private let currentUserID: () -> String?

    init(modelContext: ModelContext, currentUserID: @escaping () -> String?) {
        self.modelContext = modelContext
        self.currentUserID = currentUserID
    }

    @discardableResult
    func findOrCreateSet(_ collection: FlashCardCollection) -> StudySet {
        let name = collection.name
        let descriptor = FetchDescriptor<StudySet>(predicate: #Predicate { $0.name == name })
        if let existing = try? modelContext.fetch(descriptor).first {
            return existing
        }
        let set = StudySet(
            name: collection.name,
            detail: collection.detail,
            iconName: collection.iconName,
            ownerUserID: currentUserID() ?? ""
        )
        modelContext.insert(set)
        return set
    }

    @discardableResult
    func createSet(name: String, detail: String, iconName: String, cards: [NewFlashCard]) -> StudySet {
        let set = makeSet(name: name, detail: detail, iconName: iconName)
        for entry in cards {
            let card = FlashCard(
                english: entry.english,
                vietnamese: entry.vietnamese,
                phonetic: entry.phonetic,
                category: entry.category,
                example: entry.example,
                isFromBuiltIn: entry.isFromBuiltIn
            )
            modelContext.insert(card)
            card.studySet = set
        }
        try? modelContext.save()
        return set
    }

    @discardableResult
    func createSet(name: String, detail: String, iconName: String, adopting cards: [FlashCard]) -> StudySet {
        let set = makeSet(name: name, detail: detail, iconName: iconName)
        for card in cards { card.studySet = set }
        try? modelContext.save()
        return set
    }

    /// Dựng + insert bộ rỗng với owner hiện tại. Dùng chung cho hai biến thể `createSet`.
    private func makeSet(name: String, detail: String, iconName: String) -> StudySet {
        let set = StudySet(
            name: name,
            detail: detail,
            iconName: iconName,
            ownerUserID: currentUserID() ?? ""
        )
        modelContext.insert(set)
        return set
    }

    func contains(english: String, in collection: FlashCardCollection) -> Bool {
        let name = collection.name
        let word = english.lowercased()
        let descriptor = FetchDescriptor<StudySet>(predicate: #Predicate { $0.name == name })
        guard let set = try? modelContext.fetch(descriptor).first else { return false }
        return set.cards.contains { $0.english.lowercased() == word }
    }

    @discardableResult
    func addCard(english: String, vietnamese: String, phonetic: String, to collection: FlashCardCollection) -> Bool {
        let set = findOrCreateSet(collection)
        let word = english.lowercased()
        guard !set.cards.contains(where: { $0.english.lowercased() == word }) else { return false }
        let card = FlashCard(english: english, vietnamese: vietnamese, phonetic: phonetic)
        modelContext.insert(card)
        card.studySet = set
        try? modelContext.save()
        return true
    }

    func addCards(_ cards: [(english: String, vietnamese: String, phonetic: String, example: String)], to collection: FlashCardCollection) {
        let set = findOrCreateSet(collection)
        var existingWords = Set(set.cards.map { $0.english.lowercased() })
        for entry in cards where !existingWords.contains(entry.english.lowercased()) {
            let card = FlashCard(english: entry.english, vietnamese: entry.vietnamese, phonetic: entry.phonetic, example: entry.example)
            modelContext.insert(card)
            card.studySet = set
            existingWords.insert(entry.english.lowercased())
        }
        try? modelContext.save()
    }

    func delete(_ set: StudySet) {
        modelContext.delete(set)
    }

    func rename(_ set: StudySet, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        set.name = trimmed
        try? modelContext.save()
    }

    func save() {
        try? modelContext.save()
    }
}
