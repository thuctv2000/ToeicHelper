import Testing
import Foundation
@testable import ToeicHelper

/// Test cho `DictationSessionViewModel` — nghiệp vụ chép chính tả tách khỏi view.
/// resultsStore trỏ temp dir; tiến trình học báo qua spy closures; player bọc closure (no-op).
@MainActor
struct DictationSessionViewModelTests {

    // MARK: - Spy + fixtures

    /// Ghi lại các sự kiện tiến trình mà VM báo lên qua closure.
    final class ProgressSpy {
        var sentenceCompleted: [Int] = []
        var lessonFinished: [Double] = []
        var activity: [(sentences: Int, seconds: Int)] = []
        var played: [String] = []
    }

    private func makeDetail(_ texts: [String], id: String = "test-dictation") -> ListeningLessonDetail {
        let sentences = texts.enumerated().map { index, text in
            ListeningSentence(
                position: index,
                speakerTag: nil,
                textDisplay: text,
                audioURL: "https://example.com/\(index).mp3",
                durationMs: 1000
            )
        }
        return ListeningLessonDetail(
            id: id,
            title: "Bài test",
            contentType: .monologue,
            topic: "office",
            subtopic: nil,
            level: .beginner,
            fullAudioURL: "https://example.com/full.mp3",
            fullAudioDurationMs: 3000,
            speakers: [],
            sentences: sentences,
            vocab: []
        )
    }

    private func makeStore(id: String = "test-dictation") -> DictationResultsStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("dict-test-\(UUID().uuidString).json")
        return DictationResultsStore(lessonID: id, fileURL: url)
    }

    private func makeVM(
        _ detail: ListeningLessonDetail,
        store: DictationResultsStore,
        spy: ProgressSpy
    ) -> DictationSessionViewModel {
        let vm = DictationSessionViewModel(detail: detail, resultsStore: store)
        vm.onSentenceCompleted = { spy.sentenceCompleted.append($0) }
        vm.onLessonFinished = { spy.lessonFinished.append($0) }
        vm.onActivity = { spy.activity.append(($0, $1)) }
        vm.playSentence = { url, _ in spy.played.append(url) }
        return vm
    }

    // MARK: - submit đúng

    @Test func submitAllCorrect_recordsCompletionAndFinishes() {
        let detail = makeDetail(["hello world", "good morning"])
        let spy = ProgressSpy()
        let vm = makeVM(detail, store: makeStore(), spy: spy)

        vm.userInput = "hello world"
        #expect(vm.submit() == true)
        #expect(vm.correctTotal == 1)
        #expect(vm.attemptedTotal == 1)
        #expect(spy.sentenceCompleted == [0])
        #expect(spy.lessonFinished.isEmpty)   // chưa xong hết câu

        vm.next()   // huỷ auto-advance, sang câu 1
        vm.userInput = "good morning"
        #expect(vm.submit() == true)

        #expect(vm.correctTotal == 2)
        #expect(vm.allAnswered)
        #expect(spy.sentenceCompleted == [0, 1])
        #expect(spy.lessonFinished == [100.0])
        #expect(spy.activity.count == 1)
        #expect(spy.activity.first?.sentences == 2)
    }

    // MARK: - submit sai

    @Test func submitWrong_doesNotRecordSentenceCompleted() {
        let detail = makeDetail(["hello world", "good morning"])
        let spy = ProgressSpy()
        let vm = makeVM(detail, store: makeStore(), spy: spy)

        vm.userInput = "zzz qqq"
        #expect(vm.submit() == false)

        #expect(vm.correctTotal == 0)
        #expect(vm.attemptedTotal == 1)
        #expect(spy.sentenceCompleted.isEmpty)
        #expect(spy.lessonFinished.isEmpty)   // câu còn lại chưa làm
    }

    // MARK: - reveal với input rỗng

    @Test func revealWithEmptyInput_stillCountsAttempted() {
        let detail = makeDetail(["hello world", "good morning"])
        let spy = ProgressSpy()
        let vm = makeVM(detail, store: makeStore(), spy: spy)

        vm.userInput = ""
        vm.reveal()

        #expect(vm.states[0].revealed)
        #expect(vm.states[0].results != nil)
        #expect(vm.attemptedTotal == 1)
        #expect(vm.correctTotal == 0)
        #expect(spy.sentenceCompleted.isEmpty)
    }

    // MARK: - hoàn thành hết câu -> finish với % + activity

    @Test func finishingAllSentences_reportsScoreAndActivity() {
        let detail = makeDetail(["hello world", "good morning"])
        let spy = ProgressSpy()
        let vm = makeVM(detail, store: makeStore(), spy: spy)

        vm.userInput = "hello world"   // đúng
        vm.submit()
        vm.next()
        vm.userInput = "zzz qqq"       // sai
        vm.submit()

        #expect(vm.allAnswered)
        #expect(spy.lessonFinished == [50.0])   // 1/2 đúng
        #expect(spy.activity.count == 1)
        #expect(spy.activity.first?.sentences == 2)
    }

    // MARK: - retryIncorrect chỉ reset câu sai + nhảy tới câu sai đầu

    @Test func retryIncorrect_resetsOnlyWrongAndJumpsToFirst() {
        let detail = makeDetail(["one", "two apples", "three"])
        let spy = ProgressSpy()
        let store = makeStore()
        let vm = makeVM(detail, store: store, spy: spy)

        vm.userInput = "one"
        vm.submit()
        vm.next()
        vm.userInput = "zzz"          // câu 1 sai
        vm.submit()
        vm.next()
        vm.userInput = "three"
        vm.submit()

        #expect(vm.incorrectIndices == [1])

        vm.retryIncorrect()

        #expect(vm.currentIndex == 1)
        #expect(vm.userInput == "")
        #expect(vm.states[1].results == nil)          // câu sai đã reset
        #expect(store.result(for: 1) == nil)          // xoá khỏi store
        #expect(vm.states[0].results != nil)          // câu đúng giữ nguyên
        #expect(vm.states[2].results != nil)
        #expect(store.result(for: 0) != nil)
    }

    // MARK: - restartAll reset sạch

    @Test func restartAll_clearsEverything() {
        let detail = makeDetail(["hello world", "good morning"])
        let spy = ProgressSpy()
        let store = makeStore()
        let vm = makeVM(detail, store: store, spy: spy)

        vm.userInput = "hello world"
        vm.submit()
        vm.next()
        vm.userInput = "good morning"
        vm.submit()

        vm.restartAll()

        #expect(vm.currentIndex == 0)
        #expect(vm.userInput == "")
        #expect(vm.attemptedTotal == 0)
        #expect(vm.correctTotal == 0)
        #expect(store.result(for: 0) == nil)
        #expect(store.result(for: 1) == nil)
    }

    // MARK: - restoreFromStore dựng lại state + set finishRecorded

    @Test func restoreFromStore_rebuildsStateAndMarksFinished() {
        let detail = makeDetail(["hello world", "good morning"])
        let store = makeStore()
        // Giả lập phiên trước đã làm xong cả 2 câu.
        store.upsert(position: 0, userInput: "hello world", correctCount: 2, totalCount: 2, revealed: false)
        store.upsert(position: 1, userInput: "good morning", correctCount: 2, totalCount: 2, revealed: false)

        let spy = ProgressSpy()
        let vm = makeVM(detail, store: store, spy: spy)
        vm.restoreFromStore()

        #expect(vm.states[0].userInput == "hello world")
        #expect(vm.states[0].results != nil)
        #expect(vm.states[1].results != nil)
        #expect(vm.attemptedTotal == 2)
        #expect(vm.userInput == "hello world")   // nạp input câu hiện tại

        // finishRecorded đã bật -> checkLessonFinished (qua reveal) không báo hoàn thành lại.
        vm.reveal()
        #expect(spy.lessonFinished.isEmpty)
    }

    // MARK: - wrongWordEntries lọc stop words + dedupe + đếm

    @Test func wrongWordEntries_filtersStopWordsDedupesAndCounts() {
        let detail = makeDetail(["the umbrella is broken", "umbrella and cat"])
        let spy = ProgressSpy()
        let vm = makeVM(detail, store: makeStore(), spy: spy)

        vm.userInput = "zzz"
        vm.submit()
        vm.next()
        vm.userInput = "zzz"
        vm.submit()

        let entries = vm.wrongWordEntries
        // Stop words (the, is, and) + từ ≤2 ký tự bị loại; dedupe theo normalize; giữ thứ tự xuất hiện.
        #expect(entries.map { $0.normalized } == ["umbrella", "broken", "cat"])
        let umbrella = entries.first { $0.normalized == "umbrella" }
        #expect(umbrella?.count == 2)
        #expect(entries.first { $0.normalized == "broken" }?.count == 1)
        #expect(entries.first { $0.normalized == "cat" }?.count == 1)
    }
}
