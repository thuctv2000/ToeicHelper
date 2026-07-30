import Foundation

/// Khoảng lọc theo ngày tạo cho danh sách từ vựng.
enum DateFilter: String, CaseIterable {
    case all = "Tất cả"
    case today = "Hôm nay"
    case yesterday = "Hôm qua"
    case thisWeek = "Tuần này"
    case thisMonth = "Tháng này"
    case custom = "Tuỳ chọn"
}

/// Logic lọc danh sách từ vựng, tách thành hàm PURE để test không cần SwiftData/SwiftUI.
/// View chỉ giữ `@Query` + state UI rồi gọi `VocabularyListViewModel.filter(...)`.
enum VocabularyListViewModel {

    /// Lọc theo ngày tạo rồi theo từ khoá. `now`/`calendar` inject được để test ổn định.
    static func filter(
        _ vocabularies: [Vocabulary],
        searchText: String,
        dateFilter: DateFilter,
        customStart: Date,
        customEnd: Date,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [Vocabulary] {
        var result = vocabularies

        switch dateFilter {
        case .all:
            break
        case .today:
            let startOfDay = calendar.startOfDay(for: now)
            result = result.filter { $0.createdAt >= startOfDay }
        case .yesterday:
            let startOfYesterday = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -1, to: now)!)
            let startOfToday = calendar.startOfDay(for: now)
            result = result.filter { $0.createdAt >= startOfYesterday && $0.createdAt < startOfToday }
        case .thisWeek:
            let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
            result = result.filter { $0.createdAt >= startOfWeek }
        case .thisMonth:
            let startOfMonth = calendar.dateInterval(of: .month, for: now)?.start ?? now
            result = result.filter { $0.createdAt >= startOfMonth }
        case .custom:
            let start = calendar.startOfDay(for: customStart)
            let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: customEnd))!
            result = result.filter { $0.createdAt >= start && $0.createdAt < end }
        }

        if !searchText.isEmpty {
            result = result.filter {
                $0.english.localizedCaseInsensitiveContains(searchText) ||
                $0.vietnamese.localizedCaseInsensitiveContains(searchText)
            }
        }

        return result
    }
}
