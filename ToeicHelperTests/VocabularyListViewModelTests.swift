import Testing
import Foundation
@testable import ToeicHelper

/// Test hàm lọc PURE của `VocabularyListViewModel` — không cần SwiftData/SwiftUI.
/// `now` cố định để các mốc ngày ổn định.
struct VocabularyListViewModelTests {

    private let calendar = Calendar(identifier: .gregorian)

    /// 2026-07-15 12:00 (giữa ngày) làm "hiện tại".
    private var now: Date {
        DateComponents(calendar: calendar, year: 2026, month: 7, day: 15, hour: 12).date!
    }

    private func vocab(_ english: String, _ vietnamese: String, daysAgo: Int, hour: Int = 12) -> Vocabulary {
        let day = calendar.date(byAdding: .day, value: -daysAgo, to: calendar.startOfDay(for: now))!
        let date = calendar.date(byAdding: .hour, value: hour, to: day)!
        return Vocabulary(english: english, vietnamese: vietnamese, createdAt: date)
    }

    private func filter(
        _ items: [Vocabulary],
        search: String = "",
        date: DateFilter = .all,
        start: Date = .now,
        end: Date = .now
    ) -> [Vocabulary] {
        VocabularyListViewModel.filter(
            items, searchText: search, dateFilter: date,
            customStart: start, customEnd: end, now: now, calendar: calendar
        )
    }

    @Test func searchMatchesEnglishOrVietnamese() {
        let items = [
            vocab("apple", "quả táo", daysAgo: 0),
            vocab("orange", "quả cam", daysAgo: 0),
            vocab("banana", "chuối", daysAgo: 0)
        ]
        // Khớp tiếng Anh (không phân biệt hoa/thường).
        #expect(filter(items, search: "APPLE").map(\.english) == ["apple"])
        // Khớp tiếng Việt.
        #expect(Set(filter(items, search: "quả").map(\.english)) == ["apple", "orange"])
        // Không khớp.
        #expect(filter(items, search: "xyz").isEmpty)
        // Rỗng -> giữ nguyên.
        #expect(filter(items, search: "").count == 3)
    }

    @Test func todayFilter() {
        let items = [
            vocab("today", "hôm nay", daysAgo: 0),
            vocab("yesterday", "hôm qua", daysAgo: 1),
            vocab("lastweek", "tuần trước", daysAgo: 8)
        ]
        #expect(filter(items, date: .today).map(\.english) == ["today"])
    }

    @Test func yesterdayFilter() {
        let items = [
            vocab("today", "hôm nay", daysAgo: 0),
            vocab("yesterday", "hôm qua", daysAgo: 1),
            vocab("twodays", "hai hôm", daysAgo: 2)
        ]
        #expect(filter(items, date: .yesterday).map(\.english) == ["yesterday"])
    }

    @Test func thisWeekFilter() {
        // now = thứ Tư 15/07/2026. Đầu tuần phụ thuộc firstWeekday của calendar.
        var cal = calendar
        cal.firstWeekday = 2 // Thứ Hai
        let items = [
            vocab("mon", "thứ 2", daysAgo: 2),   // 13/07 (trong tuần)
            vocab("today", "hôm nay", daysAgo: 0),
            vocab("lastweek", "tuần trước", daysAgo: 9)
        ]
        let result = VocabularyListViewModel.filter(
            items, searchText: "", dateFilter: .thisWeek,
            customStart: .now, customEnd: .now, now: now, calendar: cal
        )
        #expect(Set(result.map(\.english)) == ["mon", "today"])
    }

    @Test func customRangeIsInclusiveOfEndDay() {
        let items = [
            vocab("d5", "ngày 5", daysAgo: 5),
            vocab("d3", "ngày 3", daysAgo: 3),
            vocab("d1", "ngày 1", daysAgo: 1)
        ]
        let start = calendar.date(byAdding: .day, value: -4, to: calendar.startOfDay(for: now))!
        let end = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now))!
        // Khoảng [d4 .. d1] -> gồm d3 và d1 (bao trọn ngày cuối), loại d5.
        #expect(Set(filter(items, date: .custom, start: start, end: end).map(\.english)) == ["d3", "d1"])
    }

    @Test func searchAndDateCombine() {
        let items = [
            vocab("apple", "quả táo", daysAgo: 0),
            vocab("apricot", "quả mơ", daysAgo: 8)
        ]
        // "quả" khớp cả hai nhưng lọc hôm nay chỉ còn apple.
        #expect(filter(items, search: "quả", date: .today).map(\.english) == ["apple"])
    }
}
