import Foundation
import Combine

/// Tiến độ đã lưu cho một bài nghe: số câu đã hoàn thành, tổng số câu, điểm tốt nhất đạt được.
struct LessonProgress: Codable, Equatable, Hashable {
    var lessonID: String
    var completedSentences: Int
    var totalSentences: Int
    var bestScore: Double
    var updatedAt: Date
    // Metadata chỉ lưu cục bộ (không đẩy lên server) — optional để JSON cũ vẫn decode được.
    var lessonTitle: String?
    var topic: String?
    /// Chỉ số các câu đã làm đúng. `nil` = dữ liệu cũ lưu trước khi có trường này, khi đó chỉ
    /// còn `completedSentences` để dựa vào. Cần thiết vì `completedSentences` là bộ đếm cộng dồn:
    /// làm đi làm lại đúng một câu cũng đẩy nó chạm tổng số câu và đánh dấu bài hoàn thành.
    var completedPositions: [Int]?

    /// Số câu đã hoàn thành thực sự: đếm câu phân biệt nếu có, và không bao giờ thụt xuống dưới
    /// `completedSentences` (giữ nguyên dữ liệu cũ và mốc do `recordLessonFinished` đặt).
    var completedCount: Int {
        max(Set(completedPositions ?? []).count, completedSentences)
    }

    var isFinished: Bool {
        totalSentences > 0 && completedCount >= totalSentences
    }
}

/// Số liệu hoạt động trong một ngày: số câu đã chép chính tả + số giây đã nghe.
struct DailyActivity: Codable, Equatable {
    var sentences: Int
    var seconds: Int
}

/// Payload dữ liệu lưu trên đĩa (JSON) cho ProgressStore.
private struct ProgressPersistedData: Codable {
    var lessonProgress: [String: LessonProgress] = [:]
    var dailyActivity: [String: DailyActivity] = [:]
}

/// Thống kê tổng hợp trả về từ GET /me/stats.
struct ListeningStats: Codable {
    var streakCurrent: Int
    var streakBest: Int
    var totalSentences: Int
    var totalSeconds: Int
    var lessonsCompleted: Int
    var last7Days: [DayCount]

    enum CodingKeys: String, CodingKey {
        case streakCurrent = "streak_current"
        case streakBest = "streak_best"
        case totalSentences = "total_sentences"
        case totalSeconds = "total_seconds"
        case lessonsCompleted = "lessons_completed"
        case last7Days = "last_7_days"
    }

    struct DayCount: Codable {
        var date: String
        var sentences: Int
    }
}

/// Lưu trữ tiến độ luyện nghe & chép chính tả cục bộ (local-first), đồng bộ ngầm với backend
/// khi có mạng. Mọi ghi lên backend đều "fire and forget": lỗi bị nuốt, dữ liệu local là nguồn
/// chân lý duy nhất.
@MainActor
final class ProgressStore: ObservableObject {
    @Published private(set) var lessonProgress: [String: LessonProgress] = [:]
    @Published private(set) var dailyActivity: [String: DailyActivity] = [:]

    private let fileManager = FileManager.default
    private let fileURL: URL
    private let reporter: ProgressReporting

    /// Không còn singleton: nhận phần network (`ProgressReporting`) qua init để mock được trong test;
    /// `fileURL` inject được (nil = file `progress.json` cũ trong Application Support/Listening —
    /// giữ nguyên schema/đường dẫn để dữ liệu người dùng cũ đọc lên bình thường).
    init(reporter: ProgressReporting, fileURL: URL? = nil) {
        self.reporter = reporter
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            let directory = appSupport.appendingPathComponent("Listening", isDirectory: true)
            try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            self.fileURL = directory.appendingPathComponent("progress.json")
        }
        load()
    }

    // MARK: - API công khai

    func progress(for lessonID: String) -> LessonProgress? {
        lessonProgress[lessonID]
    }

    /// Ghi nhận một câu vừa làm đúng. `position` là chỉ số câu trong bài — làm lại cùng một câu
    /// không cộng thêm, nhờ vậy không thể đẩy bài lên "hoàn thành" bằng cách lặp một câu.
    func recordSentenceCompleted(lessonID: String, position: Int, totalSentences: Int, lessonTitle: String? = nil, topic: String? = nil) {
        var record = lessonProgress[lessonID] ?? LessonProgress(
            lessonID: lessonID, completedSentences: 0, totalSentences: totalSentences, bestScore: 0, updatedAt: .now
        )
        var positions = Set(record.completedPositions ?? [])
        positions.insert(position)
        record.completedPositions = positions.sorted()
        record.completedSentences = min(max(record.completedSentences, positions.count), totalSentences)
        record.totalSentences = totalSentences
        record.updatedAt = .now
        if let lessonTitle { record.lessonTitle = lessonTitle }
        if let topic { record.topic = topic }
        lessonProgress[lessonID] = record
        persist()
    }

    func recordLessonFinished(lessonID: String, totalSentences: Int, score: Double, lessonTitle: String? = nil, topic: String? = nil) {
        var record = lessonProgress[lessonID] ?? LessonProgress(
            lessonID: lessonID, completedSentences: totalSentences, totalSentences: totalSentences, bestScore: 0, updatedAt: .now
        )
        record.completedSentences = totalSentences
        record.totalSentences = totalSentences
        record.bestScore = max(record.bestScore, score)
        record.updatedAt = .now
        if let lessonTitle { record.lessonTitle = lessonTitle }
        if let topic { record.topic = topic }
        lessonProgress[lessonID] = record
        persist()

        Task { await pushLessonProgress(record) }
    }

    /// Tối đa `limit` bài học chưa hoàn thành, mới học gần đây nhất (có metadata để hiển thị).
    func recentUnfinishedLessons(limit: Int = 5) -> [LessonProgress] {
        lessonProgress.values
            .filter { !$0.isFinished && $0.lessonTitle != nil }
            .sorted { $0.updatedAt > $1.updatedAt }
            .prefix(limit)
            .map { $0 }
    }

    /// Số bài đã hoàn thành trong một chủ đề (chỉ tính record có lưu topic).
    func completedLessonCount(inTopic topic: String) -> Int {
        lessonProgress.values.filter { $0.topic == topic && $0.isFinished }.count
    }

    func recordActivity(sentences: Int, seconds: Int, date: Date = .now) {
        let key = Self.dayKey(for: date)
        var activity = dailyActivity[key] ?? DailyActivity(sentences: 0, seconds: 0)
        activity.sentences += sentences
        activity.seconds += seconds
        dailyActivity[key] = activity
        persist()

        Task { await pushActivity(dateKey: key, activity: activity) }
    }

    /// Xoá toàn bộ tiến độ/hoạt động lưu cục bộ (dùng khi xoá tài khoản). Không gọi backend.
    func clearLocal() {
        lessonProgress = [:]
        dailyActivity = [:]
        try? fileManager.removeItem(at: fileURL)
    }

    /// Đồng bộ toàn bộ: đẩy tiến độ + hoạt động lên backend, rồi kéo GET /me/progress về
    /// và gộp theo `updatedAt` mới nhất thắng. Best-effort, không throw ra ngoài.
    func syncNow() async {
        for record in lessonProgress.values {
            await pushLessonProgress(record)
        }
        // Đẩy hoạt động của hôm nay (và hôm qua nếu có) để không bỏ sót khi mở app sau nửa đêm.
        if let today = dailyActivity[Self.dayKey(for: .now)] {
            await pushActivity(dateKey: Self.dayKey(for: .now), activity: today)
        }

        do {
            let remote = try await reporter.fetchMyProgress()
            mergeRemote(remote)
        } catch {
            // Không có mạng / backend 503: giữ nguyên dữ liệu local.
        }
    }

    // MARK: - Streak (tính cục bộ, dùng làm fallback khi không có /me/stats)

    var currentStreak: Int {
        streaks().current
    }

    var bestStreak: Int {
        streaks().best
    }

    /// Đếm số ngày liên tiếp có hoạt động (sentences > 0), lùi từ hôm nay; best = chuỗi dài nhất từng có.
    private func streaks() -> (current: Int, best: Int) {
        let calendar = Calendar.current
        // Tính mọi ngày CÓ HỌC, không riêng ngày có chép chính tả: học Flash Cards hoặc chỉ nghe
        // bài đều ghi `seconds` mà `sentences` = 0, lọc theo sentences sẽ bỏ sót các ngày đó.
        let sortedDays = dailyActivity
            .filter { $0.value.sentences > 0 || $0.value.seconds > 0 }
            .compactMap { key -> Date? in Self.date(fromKey: key.key) }
            .sorted()

        guard !sortedDays.isEmpty else { return (0, 0) }

        var best = 0
        var run = 0
        var previous: Date?
        for day in sortedDays {
            if let previous, calendar.isDate(day, inSameDayAs: calendar.date(byAdding: .day, value: 1, to: previous) ?? day) {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
            previous = day
        }

        // current: đếm lùi từ hôm nay (hoặc hôm qua nếu hôm nay chưa có hoạt động) miễn là liên tục.
        var current = 0
        var cursor = calendar.startOfDay(for: .now)
        let daySet = Set(sortedDays.map { calendar.startOfDay(for: $0) })
        if !daySet.contains(cursor) {
            cursor = calendar.date(byAdding: .day, value: -1, to: cursor) ?? cursor
        }
        while daySet.contains(cursor) {
            current += 1
            cursor = calendar.date(byAdding: .day, value: -1, to: cursor) ?? cursor
        }

        return (current, best)
    }

    var totalSentencesAllTime: Int {
        dailyActivity.values.reduce(0) { $0 + $1.sentences }
    }

    var totalSecondsAllTime: Int {
        dailyActivity.values.reduce(0) { $0 + $1.seconds }
    }

    var lessonsCompletedCount: Int {
        lessonProgress.values.filter { $0.totalSentences > 0 && $0.completedSentences >= $0.totalSentences }.count
    }

    /// Số câu đã chép chính tả trong 7 ngày gần nhất, kèm ngày (chuỗi "YYYY-MM-DD"), theo thứ tự tăng dần.
    func last7DaysSentenceCounts() -> [(date: String, sentences: Int)] {
        let calendar = Calendar.current
        var result: [(String, Int)] = []
        for offset in stride(from: 6, through: 0, by: -1) {
            let day = calendar.date(byAdding: .day, value: -offset, to: .now) ?? .now
            let key = Self.dayKey(for: day)
            result.append((key, dailyActivity[key]?.sentences ?? 0))
        }
        return result
    }

    // MARK: - Network helpers (fire and forget)

    private func pushLessonProgress(_ record: LessonProgress) async {
        do {
            try await reporter.putProgress(
                lessonID: record.lessonID,
                completedSentences: record.completedSentences,
                totalSentences: record.totalSentences,
                score: record.bestScore
            )
        } catch {
            // Bỏ qua lỗi mạng/503 — dữ liệu local vẫn là nguồn chân lý.
        }
    }

    private func pushActivity(dateKey: String, activity: DailyActivity) async {
        do {
            try await reporter.postActivity(date: dateKey, sentencesCompleted: activity.sentences, secondsListened: activity.seconds)
        } catch {
            // Bỏ qua lỗi mạng/503.
        }
    }

    private func mergeRemote(_ remote: [RemoteLessonProgressPublic]) {
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let isoFormatterNoFraction = ISO8601DateFormatter()

        for entry in remote {
            let remoteDate = isoFormatter.date(from: entry.updatedAt) ?? isoFormatterNoFraction.date(from: entry.updatedAt) ?? .distantPast
            let remoteRecord = LessonProgress(
                lessonID: entry.lessonID,
                completedSentences: entry.completedSentences,
                totalSentences: entry.totalSentences,
                bestScore: entry.score,
                updatedAt: remoteDate
            )
            if let local = lessonProgress[entry.lessonID] {
                if remoteDate > local.updatedAt {
                    // Server không biết metadata cục bộ — giữ lại title/topic và danh sách câu
                    // đã làm đúng (server chỉ lưu tổng số, ghi đè sẽ mất chi tiết từng câu).
                    var merged = remoteRecord
                    merged.lessonTitle = local.lessonTitle
                    merged.topic = local.topic
                    merged.completedPositions = local.completedPositions
                    lessonProgress[entry.lessonID] = merged
                }
            } else {
                lessonProgress[entry.lessonID] = remoteRecord
            }
        }
        persist()
    }

    // MARK: - Persistence

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        guard let decoded = try? JSONDecoder().decode(ProgressPersistedData.self, from: data) else { return }
        lessonProgress = decoded.lessonProgress
        dailyActivity = decoded.dailyActivity
    }

    private func persist() {
        let payload = ProgressPersistedData(lessonProgress: lessonProgress, dailyActivity: dailyActivity)
        guard let data = try? JSONEncoder().encode(payload) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    static func dayKey(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = .current
        return formatter.string(from: date)
    }

    static func date(fromKey key: String) -> Date? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = .current
        return formatter.date(from: key)
    }
}
