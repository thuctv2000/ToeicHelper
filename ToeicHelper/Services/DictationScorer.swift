import Foundation

/// Kết quả so khớp một từ trong đáp án chuẩn với bài làm của người dùng.
enum DictationWordResult: Equatable {
    case correct(String)
    case wrong(String)   // từ đúng (hiển thị) nhưng người dùng gõ sai/thiếu
}

/// Kết quả phân loại một từ người dùng đã gõ: khớp với đáp án hay sai/thừa.
enum DictationUserWordResult: Equatable {
    case matched(String)
    case wrong(String)
}

/// So khớp từng từ giữa câu người dùng gõ và transcript chuẩn, bỏ qua hoa/thường và dấu câu.
/// Dùng thuật toán LCS (longest common subsequence) đơn giản trên danh sách từ đã chuẩn hoá.
enum DictationScorer {
    static func normalize(_ word: String) -> String {
        word.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    static func words(from text: String) -> [String] {
        text.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }

    /// Trả về danh sách kết quả theo thứ tự của đáp án chuẩn (`expected`).
    static func score(userInput: String, expected: String) -> (results: [DictationWordResult], correctCount: Int, totalCount: Int) {
        let expectedWords = words(from: expected)
        let userWords = words(from: userInput)
        let expectedNorm = expectedWords.map(normalize)
        let userNorm = userWords.map(normalize)

        let lcs = longestCommonSubsequenceIndices(expectedNorm, userNorm)

        var results: [DictationWordResult] = []
        var correctCount = 0
        for (index, word) in expectedWords.enumerated() {
            if lcs.contains(index) {
                results.append(.correct(word))
                correctCount += 1
            } else {
                results.append(.wrong(word))
            }
        }
        return (results, correctCount, expectedWords.count)
    }

    /// Biến thể của `score` trả thêm phân loại phía người dùng gõ (từ nào khớp LCS, từ nào sai/thừa).
    static func scoreWithUserSide(
        userInput: String,
        expected: String
    ) -> (results: [DictationWordResult], userResults: [DictationUserWordResult], correctCount: Int, totalCount: Int) {
        let expectedWords = words(from: expected)
        let userWords = words(from: userInput)
        let expectedNorm = expectedWords.map(normalize)
        let userNorm = userWords.map(normalize)

        let (aIndices, bIndices) = longestCommonSubsequenceIndicesBoth(expectedNorm, userNorm)

        var results: [DictationWordResult] = []
        var correctCount = 0
        for (index, word) in expectedWords.enumerated() {
            if aIndices.contains(index) {
                results.append(.correct(word))
                correctCount += 1
            } else {
                results.append(.wrong(word))
            }
        }

        var userResults: [DictationUserWordResult] = []
        for (index, word) in userWords.enumerated() {
            if bIndices.contains(index) {
                userResults.append(.matched(word))
            } else {
                userResults.append(.wrong(word))
            }
        }

        return (results, userResults, correctCount, expectedWords.count)
    }

    /// Trả về tập chỉ số trong `a` thuộc dãy con chung dài nhất giữa `a` và `b`.
    private static func longestCommonSubsequenceIndices(_ a: [String], _ b: [String]) -> Set<Int> {
        longestCommonSubsequenceIndicesBoth(a, b).aIndices
    }

    /// Trả về đồng thời tập chỉ số của `a` và của `b` thuộc dãy con chung dài nhất giữa hai bên.
    private static func longestCommonSubsequenceIndicesBoth(_ a: [String], _ b: [String]) -> (aIndices: Set<Int>, bIndices: Set<Int>) {
        let n = a.count, m = b.count
        guard n > 0, m > 0 else { return ([], []) }

        var dp = Array(repeating: Array(repeating: 0, count: m + 1), count: n + 1)
        for i in stride(from: n - 1, through: 0, by: -1) {
            for j in stride(from: m - 1, through: 0, by: -1) {
                if a[i] == b[j] {
                    dp[i][j] = dp[i + 1][j + 1] + 1
                } else {
                    dp[i][j] = max(dp[i + 1][j], dp[i][j + 1])
                }
            }
        }

        var aIndices = Set<Int>()
        var bIndices = Set<Int>()
        var i = 0, j = 0
        while i < n && j < m {
            if a[i] == b[j] {
                aIndices.insert(i)
                bIndices.insert(j)
                i += 1
                j += 1
            } else if dp[i + 1][j] >= dp[i][j + 1] {
                i += 1
            } else {
                j += 1
            }
        }
        return (aIndices, bIndices)
    }
}
