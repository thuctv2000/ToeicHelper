import Foundation

/// Trạng thái đã lưu cho một câu: input người dùng gõ, kết quả chấm (nếu đã kiểm tra/xem đáp án),
/// và mức gợi ý đã dùng. Lưu theo mảng song song với `sentences` để cho phép back/forward mà
/// không mất dữ liệu và không đếm điểm trùng lặp.
struct DictationSentenceState {
    var userInput: String = ""
    var results: [DictationDetailedWordResult]?
    var userResults: [DictationDetailedUserWordResult]?
    var revealed = false
    var hintLevel = 0   // 0 = tắt, 1 = số từ, 2 = + chữ cái đầu
    /// Chỉ số các từ trong câu người dùng đã tap để lộ nguyên từ (gợi ý theo từng từ).
    var revealedWordIndices: Set<Int> = []
}

/// Một từ người dùng nghe sai trong bài chép chính tả (dạng gốc + số lần sai).
struct WrongWordEntry: Identifiable {
    let word: String        // dạng gốc trong đáp án
    let normalized: String  // dạng normalize để dedupe/so khớp vocab
    let count: Int          // số lần sai
    var id: String { normalized }
}
