import Testing
import Foundation
@testable import ToeicHelper

@MainActor
struct NotepadViewModelTests {

    // MARK: - Mocks

    struct MockTranslator: TranslationProviding {
        var translation: String = "bản dịch"
        var phonetic: String = "/test/"
        var translateError: Error?
        var phoneticError: Error?

        func translate(word: String) async throws -> String {
            if let translateError { throw translateError }
            return translation
        }
        func fetchPhonetic(word: String) async throws -> String {
            if let phoneticError { throw phoneticError }
            return phonetic
        }
    }

    final class MockVocabularyRepository: VocabularyRepository {
        var existing: Set<String> = []
        var added: [(english: String, vietnamese: String)] = []

        func all() -> [Vocabulary] { [] }
        func exists(english: String) -> Bool {
            existing.contains(english.trimmingCharacters(in: .whitespaces).lowercased())
        }
        @discardableResult
        func add(english: String, vietnamese: String, phonetic: String, apiTranslation: String) -> Vocabulary {
            added.append((english.trimmingCharacters(in: .whitespaces), vietnamese))
            return Vocabulary(english: english, vietnamese: vietnamese)
        }
        func delete(_ vocab: Vocabulary) {}
    }

    final class MockFlashCardRepository: FlashCardRepository {
        var addedCards: [(english: String, collection: FlashCardCollection)] = []

        func findOrCreateSet(_ collection: FlashCardCollection) -> StudySet { StudySet(name: collection.name) }
        func contains(english: String, in collection: FlashCardCollection) -> Bool { false }
        @discardableResult
        func addCard(english: String, vietnamese: String, phonetic: String, to collection: FlashCardCollection) -> Bool {
            addedCards.append((english, collection))
            return true
        }
        func addCards(_ cards: [(english: String, vietnamese: String, phonetic: String, example: String)], to collection: FlashCardCollection) {}
        @discardableResult
        func createSet(name: String, detail: String, iconName: String, cards: [NewFlashCard]) -> StudySet {
            StudySet(name: name, detail: detail, iconName: iconName)
        }
        @discardableResult
        func createSet(name: String, detail: String, iconName: String, adopting cards: [FlashCard]) -> StudySet {
            StudySet(name: name, detail: detail, iconName: iconName)
        }
        func delete(_ set: StudySet) {}
        func rename(_ set: StudySet, to newName: String) {}
        func save() {}
    }

    private func makeVM(
        translator: MockTranslator = MockTranslator(),
        vocab: MockVocabularyRepository? = nil,
        flash: MockFlashCardRepository? = nil
    ) -> NotepadViewModel {
        let vocab = vocab ?? MockVocabularyRepository()
        let flash = flash ?? MockFlashCardRepository()
        let vm = NotepadViewModel()
        vm.configure(translator: translator, vocabRepository: vocab, flashCardRepository: flash)
        return vm
    }

    // MARK: - Lookup

    @Test func lookupFillsTranslationAndPhonetic() async {
        let vm = makeVM(translator: MockTranslator(translation: "cuộc họp", phonetic: "/ˈmiːtɪŋ/"))
        vm.english = "meeting"
        await vm.lookup()
        #expect(vm.apiTranslation == "cuộc họp")
        #expect(vm.vietnamese == "cuộc họp")   // để trống -> điền bằng bản dịch
        #expect(vm.phonetic == "/ˈmiːtɪŋ/")
        #expect(vm.isLoading == false)
        #expect(vm.errorMessage == nil)
    }

    @Test func lookupDoesNotOverrideExistingVietnamese() async {
        let vm = makeVM(translator: MockTranslator(translation: "máy"))
        vm.english = "machine"
        vm.vietnamese = "cỗ máy"   // người dùng nhập sẵn
        await vm.lookup()
        #expect(vm.apiTranslation == "máy")
        #expect(vm.vietnamese == "cỗ máy")   // giữ nguyên
    }

    @Test func lookupSetsErrorWhenTranslateFails() async {
        var t = MockTranslator()
        t.translateError = URLError(.notConnectedToInternet)
        let vm = makeVM(translator: t)
        vm.english = "x"
        await vm.lookup()
        #expect(vm.errorMessage != nil)
        #expect(vm.isLoading == false)
    }

    // MARK: - Save

    @Test func saveAddsVocabulary() {
        let vocab = MockVocabularyRepository()
        let vm = makeVM(vocab: vocab)
        vm.english = "office"
        vm.vietnamese = "văn phòng"
        #expect(vm.save() == true)
        #expect(vocab.added.map(\.english) == ["office"])
    }

    @Test func saveBlockedOnDuplicate() {
        let vocab = MockVocabularyRepository()
        vocab.existing = ["office"]
        let vm = makeVM(vocab: vocab)
        vm.english = "Office"
        vm.vietnamese = "văn phòng"
        #expect(vm.save() == false)
        #expect(vocab.added.isEmpty)
        #expect(vm.duplicateMessage == "Đã có từ này")
    }

    @Test func saveWithFlashcardAddsBoth() {
        let vocab = MockVocabularyRepository()
        let flash = MockFlashCardRepository()
        let vm = makeVM(vocab: vocab, flash: flash)
        vm.english = "invoice"
        vm.vietnamese = "hoá đơn"
        #expect(vm.saveWithFlashcard() == true)
        #expect(vocab.added.count == 1)
        #expect(flash.addedCards.map(\.english) == ["invoice"])
        #expect(flash.addedCards.first?.collection == .notepad)
    }

    @Test func canSaveRequiresBothFields() {
        let vm = makeVM()
        #expect(vm.canSave == false)
        vm.english = "word"
        #expect(vm.canSave == false)
        vm.vietnamese = "từ"
        #expect(vm.canSave == true)
    }
}
