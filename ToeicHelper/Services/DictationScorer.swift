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

/// Kết quả chấm "chi tiết" phía đáp án chuẩn: ngoài đúng/sai còn có "gần đúng" (near-miss),
/// tức người dùng gõ một từ chỉ lệch 1–2 ký tự so với đáp án. Không tính là đúng khi tính điểm.
enum DictationDetailedWordResult: Equatable {
    case correct(String)
    case nearMiss(expected: String, typed: String)
    case wrong(String)
}

/// Kết quả chấm "chi tiết" phía người dùng gõ: khớp / gần đúng / sai (thừa).
enum DictationDetailedUserWordResult: Equatable {
    case matched(String)
    case nearMiss(String)   // từ người dùng gõ (gần đúng)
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

    /// Chấm chi tiết: chạy LCS như `scoreWithUserSide`, rồi với các từ chưa khớp, ghép expected–typed
    /// theo thứ tự tương đối (trong khoảng giữa hai mốc match liền kề của LCS) và đánh dấu "gần đúng"
    /// (near-miss) nếu khoảng cách Damerau-Levenshtein trên dạng normalize ≤ 1 (từ ≤ 4 ký tự) hoặc ≤ 2
    /// (từ dài hơn). `correctCount` chỉ đếm từ đúng thật (không tính near-miss), để câu chỉ "đúng 100%"
    /// khi mọi từ đều correct.
    static func scoreDetailed(
        userInput: String,
        expected: String
    ) -> (results: [DictationDetailedWordResult], userResults: [DictationDetailedUserWordResult], correctCount: Int, totalCount: Int) {
        let expectedWords = words(from: expected)
        let userWords = words(from: userInput)
        let expectedNorm = expectedWords.map(normalize)
        let userNorm = userWords.map(normalize)

        let n = expectedWords.count
        let m = userWords.count

        let matchPairs = longestCommonSubsequencePairs(expectedNorm, userNorm)

        // Khởi tạo: từ trong LCS là correct/matched; các từ còn lại tạm coi là wrong.
        var expectedKind = [DictationDetailedWordResult?](repeating: nil, count: n)
        var userKind = [DictationDetailedUserWordResult?](repeating: nil, count: m)
        for (ei, ui) in matchPairs {
            expectedKind[ei] = .correct(expectedWords[ei])
            userKind[ui] = .matched(userWords[ui])
        }

        // Ghép các từ chưa khớp trong từng khoảng giữa hai mốc match liền kề (kể cả hai đầu).
        var anchors: [(Int, Int)] = [(-1, -1)]
        anchors.append(contentsOf: matchPairs)
        anchors.append((n, m))

        for k in 0..<(anchors.count - 1) {
            let (prevE, prevU) = anchors[k]
            let (nextE, nextU) = anchors[k + 1]
            let gapExpected = Array((prevE + 1)..<nextE)
            let gapUser = Array((prevU + 1)..<nextU)
            for pairIndex in 0..<min(gapExpected.count, gapUser.count) {
                let ei = gapExpected[pairIndex]
                let ui = gapUser[pairIndex]
                let expNorm = expectedNorm[ei]
                let usrNorm = userNorm[ui]
                let threshold = expNorm.count <= 4 ? 1 : 2
                if !expNorm.isEmpty, !usrNorm.isEmpty,
                   damerauLevenshtein(expNorm, usrNorm) <= threshold {
                    expectedKind[ei] = .nearMiss(expected: expectedWords[ei], typed: userWords[ui])
                    userKind[ui] = .nearMiss(userWords[ui])
                }
            }
        }

        var results: [DictationDetailedWordResult] = []
        var correctCount = 0
        for index in 0..<n {
            let kind = expectedKind[index] ?? .wrong(expectedWords[index])
            if case .correct = kind { correctCount += 1 }
            results.append(kind)
        }

        var userResults: [DictationDetailedUserWordResult] = []
        for index in 0..<m {
            userResults.append(userKind[index] ?? .wrong(userWords[index]))
        }

        return (results, userResults, correctCount, n)
    }

    /// Khoảng cách Damerau-Levenshtein (optimal string alignment) giữa hai chuỗi, tính trên ký tự.
    /// Cho phép chèn/xoá/thay thế và hoán vị hai ký tự liền kề.
    static func damerauLevenshtein(_ a: String, _ b: String) -> Int {
        let s = Array(a)
        let t = Array(b)
        let n = s.count
        let m = t.count
        if n == 0 { return m }
        if m == 0 { return n }

        var dist = Array(repeating: Array(repeating: 0, count: m + 1), count: n + 1)
        for i in 0...n { dist[i][0] = i }
        for j in 0...m { dist[0][j] = j }

        for i in 1...n {
            for j in 1...m {
                let cost = s[i - 1] == t[j - 1] ? 0 : 1
                dist[i][j] = min(
                    dist[i - 1][j] + 1,          // xoá
                    dist[i][j - 1] + 1,          // chèn
                    dist[i - 1][j - 1] + cost    // thay thế
                )
                if i > 1, j > 1, s[i - 1] == t[j - 2], s[i - 2] == t[j - 1] {
                    dist[i][j] = min(dist[i][j], dist[i - 2][j - 2] + 1) // hoán vị
                }
            }
        }
        return dist[n][m]
    }

    /// Trả về danh sách cặp chỉ số (chỉ số trong `a`, chỉ số trong `b`) theo thứ tự của dãy con
    /// chung dài nhất giữa `a` và `b`.
    private static func longestCommonSubsequencePairs(_ a: [String], _ b: [String]) -> [(Int, Int)] {
        let n = a.count, m = b.count
        guard n > 0, m > 0 else { return [] }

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

        var pairs: [(Int, Int)] = []
        var i = 0, j = 0
        while i < n && j < m {
            if a[i] == b[j] {
                pairs.append((i, j))
                i += 1
                j += 1
            } else if dp[i + 1][j] >= dp[i][j + 1] {
                i += 1
            } else {
                j += 1
            }
        }
        return pairs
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
