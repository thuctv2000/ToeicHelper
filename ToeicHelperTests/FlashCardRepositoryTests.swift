import Testing
import Foundation
import SwiftData
@testable import ToeicHelper

/// Test `SwiftDataFlashCardRepository` trên in-memory `ModelContainer`.
@MainActor
struct FlashCardRepositoryTests {

    private func makeRepo(userID: String = "user-1") throws -> (SwiftDataFlashCardRepository, ModelContext) {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: StudySet.self, FlashCard.self, Vocabulary.self,
            configurations: config
        )
        let context = ModelContext(container)
        let repo = SwiftDataFlashCardRepository(modelContext: context, currentUserID: { userID })
        return (repo, context)
    }

    private func sets(_ context: ModelContext) -> [StudySet] {
        (try? context.fetch(FetchDescriptor<StudySet>())) ?? []
    }

    @Test func findOrCreateSetIsIdempotent() throws {
        let (repo, context) = try makeRepo()
        let first = repo.findOrCreateSet(.listening)
        let second = repo.findOrCreateSet(.listening)
        #expect(first === second)
        #expect(first.name == FlashCardCollection.listening.name)
        #expect(first.ownerUserID == "user-1")
        // Chỉ một bộ được tạo.
        #expect(sets(context).filter { $0.name == FlashCardCollection.listening.name }.count == 1)
    }

    @Test func notepadAndListeningAreSeparateSets() throws {
        let (repo, context) = try makeRepo()
        repo.findOrCreateSet(.notepad)
        repo.findOrCreateSet(.listening)
        let names = Set(sets(context).map(\.name))
        #expect(names == [FlashCardCollection.notepad.name, FlashCardCollection.listening.name])
    }

    @Test func addCardDedupesCaseInsensitively() throws {
        let (repo, context) = try makeRepo()
        let added1 = repo.addCard(english: "Meeting", vietnamese: "cuộc họp", phonetic: "", to: .listening)
        let added2 = repo.addCard(english: "meeting", vietnamese: "khác", phonetic: "", to: .listening)
        #expect(added1 == true)
        #expect(added2 == false)   // trùng (khác hoa/thường) -> không thêm
        let set = sets(context).first { $0.name == FlashCardCollection.listening.name }
        #expect(set?.cards.count == 1)
        // Giữ nghĩa của lần thêm đầu.
        #expect(set?.cards.first?.vietnamese == "cuộc họp")
    }

    @Test func containsReflectsAddedCards() throws {
        let (repo, _) = try makeRepo()
        #expect(repo.contains(english: "invoice", in: .listening) == false)
        repo.addCard(english: "invoice", vietnamese: "hoá đơn", phonetic: "", to: .listening)
        #expect(repo.contains(english: "INVOICE", in: .listening) == true)
        // Bộ khác không lẫn.
        #expect(repo.contains(english: "invoice", in: .notepad) == false)
    }

    @Test func addCardsBulkDedupes() throws {
        let (repo, context) = try makeRepo()
        repo.addCard(english: "apple", vietnamese: "táo", phonetic: "", to: .listening)
        repo.addCards([
            ("apple", "táo-2", "", ""),                      // trùng
            ("banana", "chuối", "", "I ate a banana."),
            ("Banana", "chuối-2", "", "")                    // trùng trong cùng lô
        ], to: .listening)
        let set = sets(context).first { $0.name == FlashCardCollection.listening.name }
        #expect(Set(set?.cards.map { $0.english.lowercased() } ?? []) == ["apple", "banana"])
        #expect(set?.cards.count == 2)
        // Câu ví dụ đi kèm phải được lưu vào thẻ, không bị bỏ rơi.
        #expect(set?.cards.first { $0.english == "banana" }?.example == "I ate a banana.")
    }

    @Test func renameTrimsAndIgnoresEmpty() throws {
        let (repo, _) = try makeRepo()
        let set = repo.findOrCreateSet(.notepad)
        repo.rename(set, to: "  Bộ mới  ")
        #expect(set.name == "Bộ mới")
        repo.rename(set, to: "   ")   // rỗng sau trim -> giữ nguyên
        #expect(set.name == "Bộ mới")
    }

    @Test func deleteRemovesSet() throws {
        let (repo, context) = try makeRepo()
        let set = repo.findOrCreateSet(.listening)
        repo.delete(set)
        #expect(sets(context).isEmpty)
    }

    // MARK: - createSet (bộ do người dùng đặt tên)

    @Test func createSetAttachesCardsAndOwner() throws {
        let (repo, context) = try makeRepo(userID: "owner-9")
        let set = repo.createSet(
            name: "Bộ của tôi",
            detail: "2 từ",
            iconName: "star.fill",
            cards: [
                NewFlashCard(english: "budget", vietnamese: "ngân sách", phonetic: "/b/"),
                NewFlashCard(english: "invoice", vietnamese: "hoá đơn", category: "Accounting", example: "Send the invoice."),
            ]
        )

        #expect(set.ownerUserID == "owner-9")
        #expect(set.cards.count == 2)
        // Mọi thẻ phải thuộc bộ ngay lúc tạo — thẻ mồ côi sẽ bị quét vào bộ "bộ cũ".
        #expect(set.cards.allSatisfy { $0.studySet === set })
        let invoice = set.cards.first { $0.english == "invoice" }
        #expect(invoice?.category == "Accounting")
        #expect(invoice?.example == "Send the invoice.")
        #expect(sets(context).count == 1)
    }

    @Test func createSetAlwaysMakesNewSetEvenWhenNameRepeats() throws {
        let (repo, context) = try makeRepo()
        repo.createSet(name: "Trùng tên", detail: "", iconName: "star.fill", cards: [])
        repo.createSet(name: "Trùng tên", detail: "", iconName: "star.fill", cards: [])
        // Khác findOrCreateSet: bộ tự do không dedupe theo tên.
        #expect(sets(context).count == 2)
    }

    @Test func createSetAdoptingMovesExistingCards() throws {
        let (repo, context) = try makeRepo(userID: "owner-3")
        let orphan = FlashCard(english: "orphan", vietnamese: "mồ côi", phonetic: "")
        context.insert(orphan)
        #expect(orphan.studySet == nil)

        let set = repo.createSet(name: "Bộ cũ", detail: "1 từ", iconName: "tray.full.fill", adopting: [orphan])

        #expect(orphan.studySet === set)
        #expect(set.ownerUserID == "owner-3")
        #expect(set.cards.count == 1)
        // Nhận nuôi, không nhân bản thẻ.
        let allCards = (try? context.fetch(FetchDescriptor<FlashCard>())) ?? []
        #expect(allCards.count == 1)
    }

    @Test func createSetEmptyCardsStillCreatesSet() throws {
        let (repo, context) = try makeRepo()
        let set = repo.createSet(name: "Rỗng", detail: "", iconName: "star.fill", cards: [])
        #expect(set.cards.isEmpty)
        #expect(sets(context).count == 1)
    }

}
