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
            ("apple", "táo-2", ""),      // trùng
            ("banana", "chuối", ""),
            ("Banana", "chuối-2", "")    // trùng trong cùng lô
        ], to: .listening)
        let set = sets(context).first { $0.name == FlashCardCollection.listening.name }
        #expect(Set(set?.cards.map { $0.english.lowercased() } ?? []) == ["apple", "banana"])
        #expect(set?.cards.count == 2)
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
}
