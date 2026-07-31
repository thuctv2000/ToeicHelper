import Foundation

/// Điều phối một phiên chép chính tả: nghe từng câu, gõ lại, chấm theo từ, lưu kết quả,
/// và báo tiến trình học lên `ProgressStore` qua closure (để test được).
///
/// Theo hình mẫu `ShadowingEngine`: dependency inject qua init, không import UIKit/SwiftUI.
/// Haptic + focus keyboard là việc của view (VM chỉ trả về `isFullyCorrect` từ `submit()`).
/// Playback được bọc qua closure `playSentence`/`stopPlayback` để view giữ `ListeningAudioPlayer`
/// (cần cho binding tốc độ phát) mà VM vẫn test được không cần audio thật.
@Observable
@MainActor
final class DictationSessionViewModel {
    // MARK: - Dependencies

    @ObservationIgnored private let detail: ListeningLessonDetail
    @ObservationIgnored private let resultsStore: DictationResultsStore

    /// Phát một câu; gọi `onFinished` khi phát xong (dùng để hẹn lần tự phát lại kế tiếp).
    @ObservationIgnored var playSentence: (String, (() -> Void)?) -> Void = { _, _ in }
    /// Dừng phát audio (khi rời màn hình).
    @ObservationIgnored var stopPlayback: () -> Void = {}
    /// Một câu vừa đúng hoàn toàn (tham số: chỉ số câu). View gọi `ProgressStore.recordSentenceCompleted`.
    @ObservationIgnored var onSentenceCompleted: (Int) -> Void = { _ in }
    /// Bài học vừa hoàn tất mọi câu (tham số: % điểm). View gọi `ProgressStore.recordLessonFinished` + sync.
    @ObservationIgnored var onLessonFinished: (Double) -> Void = { _ in }
    /// Ghi nhận hoạt động học (tham số: số câu, số giây). View gọi `ProgressStore.recordActivity`.
    @ObservationIgnored var onActivity: (Int, Int) -> Void = { _, _ in }

    /// Số lần tự phát lại mỗi câu (1–3). View đồng bộ từ `@AppStorage("dictationRepeatCount")`.
    @ObservationIgnored var repeatCount: Int = 1

    // MARK: - State hiển thị

    private(set) var currentIndex = 0
    var userInput = ""
    private(set) var states: [DictationSentenceState]

    // MARK: - State nội bộ (không quan sát)

    @ObservationIgnored private var didRestore = false
    @ObservationIgnored private var finishRecorded = false
    @ObservationIgnored private var sessionStart: Date?
    @ObservationIgnored private var autoAdvanceTask: Task<Void, Never>?
    @ObservationIgnored private var repeatTask: Task<Void, Never>?
    /// Token tăng dần mỗi lần bắt đầu phát câu mới; callback phát cũ so token để tự huỷ.
    @ObservationIgnored private var playGeneration = 0

    /// Khoảng nghỉ giữa các lần tự phát lại (giây).
    private static let repeatGapSeconds: UInt64 = 800_000_000
    /// Trần thời gian ghi nhận cho một phiên học (chống giá trị bất thường, vd để app mở qua đêm).
    private static let maxSessionSeconds = 2 * 60 * 60

    init(detail: ListeningLessonDetail, resultsStore: DictationResultsStore) {
        self.detail = detail
        self.resultsStore = resultsStore
        self.states = Array(repeating: DictationSentenceState(), count: detail.sentences.count)
    }

    // MARK: - Truy cập câu

    var sentences: [ListeningSentence] { detail.sentences }

    var currentSentence: ListeningSentence? {
        guard sentences.indices.contains(currentIndex) else { return nil }
        return sentences[currentIndex]
    }

    // MARK: - Vòng đời màn hình

    /// Vào màn hình: mở mốc thời gian, khôi phục kết quả đã lưu, phát câu đầu.
    func start() {
        sessionStart = .now
        restoreFromStore()
        playCurrent()
    }

    /// Rời màn hình: huỷ mọi tác vụ, dừng phát, chốt thời gian học còn lại.
    func stop() {
        autoAdvanceTask?.cancel()
        cancelRepeat()
        stopPlayback()
        flushStudyTime()
    }

    // MARK: - Điểm số / tổng kết (tính lại từ mảng trạng thái, tránh đếm trùng)

    /// Tổng số câu đúng hoàn toàn.
    var correctTotal: Int {
        states.reduce(0) { partial, state in
            guard let results = state.results else { return partial }
            let allCorrect = results.allSatisfy { if case .correct = $0 { return true } else { return false } }
            return partial + (allCorrect && !results.isEmpty ? 1 : 0)
        }
    }

    /// Tổng số câu đã có kết quả (đã thử).
    var attemptedTotal: Int {
        states.filter { $0.results != nil }.count
    }

    /// Đã có kết quả cho toàn bộ câu trong bài.
    var allAnswered: Bool {
        sentences.count > 0 && attemptedTotal == sentences.count
    }

    /// Các câu chưa đúng 100% (đã có kết quả nhưng còn từ chưa đúng thật — sai hoặc gần đúng).
    var incorrectIndices: [Int] {
        sentences.indices.filter { index in
            guard let results = states[index].results, !results.isEmpty else { return false }
            return results.contains { if case .correct = $0 { return false } else { return true } }
        }
    }

    /// Phần trăm đúng của một câu đã có kết quả.
    func percent(for index: Int) -> Int {
        guard let results = states[index].results, !results.isEmpty else { return 0 }
        let correct = results.reduce(0) { if case .correct = $1 { return $0 + 1 } else { return $0 } }
        return Int((Double(correct) / Double(results.count) * 100).rounded())
    }

    var totalPercent: Int {
        sentences.isEmpty ? 0 : Int((Double(correctTotal) / Double(sentences.count) * 100).rounded())
    }

    /// Các stop word phổ biến bị loại khỏi "sổ từ nghe sai" (không đáng thêm vào flashcard).
    static let stopWords: Set<String> = [
        "a", "an", "the", "is", "are", "was", "were", "am", "be", "been", "being",
        "to", "of", "in", "on", "at", "by", "for", "with", "as", "from", "into", "up",
        "and", "or", "but", "if", "so", "than", "then",
        "it", "its", "that", "this", "these", "those", "there", "here",
        "he", "she", "they", "we", "you", "him", "her", "them", "us", "his", "our", "your",
        "do", "did", "does", "has", "had", "have", "will", "would", "can", "could",
        "not", "no", "yes", "out", "off"
    ]

    /// Từ người dùng nghe sai gom từ mọi câu đã chấm (chỉ .wrong): dạng gốc trong đáp án,
    /// dedupe theo normalize, bỏ từ ≤ 2 ký tự và stop words, kèm số lần sai.
    var wrongWordEntries: [WrongWordEntry] {
        var order: [String] = []
        var display: [String: String] = [:]
        var counts: [String: Int] = [:]
        for state in states {
            guard let results = state.results else { continue }
            for result in results {
                guard case .wrong(let word) = result else { continue }
                let norm = DictationScorer.normalize(word)
                guard norm.count > 2, !Self.stopWords.contains(norm) else { continue }
                if display[norm] == nil {
                    display[norm] = word
                    order.append(norm)
                }
                counts[norm, default: 0] += 1
            }
        }
        return order.map { WrongWordEntry(word: display[$0] ?? $0, normalized: $0, count: counts[$0] ?? 1) }
    }

    // MARK: - Hành động chấm / lộ đáp án

    /// Chấm câu hiện tại. Trả về `nil` nếu không có gì để chấm (câu đã chấm hoặc rỗng), ngược lại
    /// trả về `isFullyCorrect` để view rung haptic + bỏ focus.
    @discardableResult
    func submit() -> Bool? {
        guard let sentence = currentSentence, states[currentIndex].results == nil else { return nil }
        let scored = DictationScorer.scoreDetailed(userInput: userInput, expected: sentence.textDisplay)
        states[currentIndex].results = scored.results
        states[currentIndex].userResults = scored.userResults
        states[currentIndex].userInput = userInput
        resultsStore.upsert(
            position: currentIndex,
            userInput: userInput,
            correctCount: scored.correctCount,
            totalCount: scored.totalCount,
            revealed: states[currentIndex].revealed
        )

        let isFullyCorrect = scored.correctCount == scored.totalCount && scored.totalCount > 0
        if isFullyCorrect {
            onSentenceCompleted(currentIndex)
        }
        checkLessonFinished()

        if isFullyCorrect, currentIndex < sentences.count - 1 {
            scheduleAutoAdvance()
        }
        return isFullyCorrect
    }

    /// Lộ đáp án câu hiện tại (chấm luôn nếu chưa chấm) và lưu lại.
    func reveal() {
        states[currentIndex].revealed = true
        if states[currentIndex].results == nil, let sentence = currentSentence {
            let scored = DictationScorer.scoreDetailed(userInput: userInput, expected: sentence.textDisplay)
            states[currentIndex].results = scored.results
            states[currentIndex].userResults = scored.userResults
            states[currentIndex].userInput = userInput
        }
        let results = states[currentIndex].results ?? []
        let correct = results.reduce(0) { if case .correct = $1 { return $0 + 1 } else { return $0 } }
        resultsStore.upsert(
            position: currentIndex,
            userInput: states[currentIndex].userInput,
            correctCount: correct,
            totalCount: results.count,
            revealed: true
        )
        checkLessonFinished()
    }

    /// Xoá kết quả của riêng câu hiện tại để gõ lại. Trước đây chỉ có "Làm lại câu sai" (reset
    /// TẤT CẢ câu sai) hoặc "Làm lại từ đầu" — muốn thử lại một câu là phải hi sinh các câu khác.
    ///
    /// Không đụng `revealed`: đã xem đáp án rồi thì lần gõ lại không còn là bài kiểm tra thật,
    /// giữ cờ đó để tổng kết vẫn trung thực.
    func retryCurrentSentence() {
        guard states[currentIndex].results != nil else { return }
        let wasRevealed = states[currentIndex].revealed
        states[currentIndex] = DictationSentenceState()
        states[currentIndex].revealed = wasRevealed
        resultsStore.clear(position: currentIndex)
        userInput = ""
        autoAdvanceTask?.cancel()
        playCurrent()
    }

    func cycleHint() {
        let level = states[currentIndex].hintLevel
        states[currentIndex].hintLevel = level >= 2 ? 0 : level + 1
    }

    /// Đánh dấu một từ trong câu hiện tại đã được tap để lộ nguyên từ.
    func revealWord(_ index: Int) {
        states[currentIndex].revealedWordIndices.insert(index)
    }

    // MARK: - Điều hướng câu

    func previous() {
        guard currentIndex > 0 else { return }
        autoAdvanceTask?.cancel()
        currentIndex -= 1
        loadStateForCurrentIndex()
        playCurrent()
    }

    func next() {
        guard currentIndex < sentences.count - 1 else { return }
        autoAdvanceTask?.cancel()
        currentIndex += 1
        loadStateForCurrentIndex()
        playCurrent()
    }

    /// Nạp lại input đã lưu (hoặc rỗng) khi chuyển câu, để back/forward không mất dữ liệu.
    private func loadStateForCurrentIndex() {
        userInput = states[currentIndex].userInput
    }

    // MARK: - Làm lại

    /// Reset các câu chưa đúng về rỗng, xoá khỏi store, nhảy tới câu sai đầu tiên.
    func retryIncorrect() {
        let targets = incorrectIndices
        guard let first = targets.first else { return }
        for index in targets {
            states[index] = DictationSentenceState()
            resultsStore.clear(position: index)
        }
        autoAdvanceTask?.cancel()
        currentIndex = first
        userInput = ""
        playCurrent()
    }

    /// Reset toàn bộ bài về rỗng và quay lại câu đầu.
    func restartAll() {
        for index in sentences.indices {
            states[index] = DictationSentenceState()
            resultsStore.clear(position: index)
        }
        autoAdvanceTask?.cancel()
        currentIndex = 0
        userInput = ""
        playCurrent()
    }

    // MARK: - Khôi phục

    /// Khôi phục input + kết quả đã chấm từ store (một lần khi vào màn hình). Kết quả từng câu
    /// được tính lại từ `userInput` đã lưu để dựng lại phần đối chiếu đáp án.
    func restoreFromStore() {
        guard !didRestore else { return }
        didRestore = true
        for index in sentences.indices {
            guard let rec = resultsStore.result(for: index) else { continue }
            states[index].userInput = rec.userInput
            states[index].revealed = rec.revealed
            let scored = DictationScorer.scoreDetailed(userInput: rec.userInput, expected: sentences[index].textDisplay)
            states[index].results = scored.results
            states[index].userResults = scored.userResults
        }
        userInput = states[currentIndex].userInput
        // Nếu khôi phục thấy bài đã hoàn tất trước đó thì không ghi nhận lại điểm hoàn thành.
        if sentences.count > 0, attemptedTotal == sentences.count {
            finishRecorded = true
        }
    }

    // MARK: - Tiến trình học

    /// Ghi nhận thời gian học thực tế kể từ `sessionStart` (kèm số câu nếu có) rồi reset mốc,
    /// đảm bảo không đếm trùng giữa lúc hoàn thành bài và lúc rời màn hình.
    private func flushStudyTime(sentences: Int = 0) {
        var seconds = 0
        if let start = sessionStart {
            seconds = min(max(Int(Date.now.timeIntervalSince(start)), 0), Self.maxSessionSeconds)
            sessionStart = nil
        }
        guard sentences > 0 || seconds > 0 else { return }
        onActivity(sentences, seconds)
    }

    /// Khi người dùng đã có kết quả cho câu cuối cùng, ghi nhận điểm hoàn thành bài học.
    private func checkLessonFinished() {
        // Bắn khi TẤT CẢ câu đã có kết quả, bất kể đang đứng ở câu nào.
        guard !finishRecorded, sentences.count > 0, attemptedTotal == sentences.count else { return }
        finishRecorded = true
        let scorePercent = attemptedTotal > 0 ? (Double(correctTotal) / Double(attemptedTotal)) * 100 : 0
        onLessonFinished(scorePercent)
        // Ghi số câu + thời gian học thực tế; mở lại mốc để phần thời gian sau khi hoàn thành
        // vẫn được tính khi rời màn hình mà không bị đếm trùng.
        flushStudyTime(sentences: sentences.count)
        sessionStart = .now
    }

    // MARK: - Phát audio

    func playCurrent() {
        guard let sentence = currentSentence else { return }
        // Bắt đầu một chu kỳ phát mới: vô hiệu hoá mọi callback/loop cũ bằng token thế hệ.
        repeatTask?.cancel()
        repeatTask = nil
        playGeneration += 1
        let count = max(1, min(repeatCount, 3))
        playRepeat(urlString: sentence.audioURL, remaining: count, generation: playGeneration)
    }

    /// Phát câu, và khi xong (nếu vẫn cùng thế hệ) hẹn lần phát kế tiếp sau `repeatGapSeconds`.
    private func playRepeat(urlString: String, remaining: Int, generation: Int) {
        guard generation == playGeneration, remaining > 0 else { return }
        playSentence(urlString) { [weak self] in
            guard let self, generation == self.playGeneration, remaining - 1 > 0 else { return }
            self.repeatTask?.cancel()
            self.repeatTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: Self.repeatGapSeconds)
                guard let self, !Task.isCancelled, generation == self.playGeneration else { return }
                self.playRepeat(urlString: urlString, remaining: remaining - 1, generation: generation)
            }
        }
    }

    /// Dừng mọi chu kỳ tự phát lại đang chạy (khi chuyển câu / rời màn hình).
    private func cancelRepeat() {
        repeatTask?.cancel()
        repeatTask = nil
        playGeneration += 1
    }

    private func scheduleAutoAdvance() {
        autoAdvanceTask?.cancel()
        autoAdvanceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard let self, !Task.isCancelled else { return }
            self.next()
        }
    }
}
