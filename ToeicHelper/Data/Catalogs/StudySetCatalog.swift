import Foundation
import SwiftData

/// Mẫu bộ từ vựng dựng sẵn để người dùng chọn nhập.
struct StudySetTemplate: Identifiable {
    let id: String
    let name: String
    let detail: String
    let iconName: String
    let words: [ToeicWord]
}

enum StudySetCatalog {

    /// Tên tiếng Việt cho từng category TOEIC (fallback về tên gốc nếu thiếu).
    static let categoryNames: [String: String] = [
        "Contracts": "Hợp đồng & Thỏa thuận",
        "Marketing": "Marketing & Quảng cáo",
        "Warranty": "Bảo hành",
        "Business Planning": "Lập kế hoạch kinh doanh",
        "Conferences": "Hội nghị",
        "Technology": "Công nghệ",
        "Office": "Văn phòng",
        "Office Procedures": "Quy trình văn phòng",
        "Electronics": "Thiết bị điện tử",
        "Correspondences": "Thư từ",
        "Recruiting": "Tuyển dụng",
        "Hiring": "Thuê nhân sự",
        "Salaries": "Lương & Phúc lợi",
        "Promotions": "Thăng tiến",
        "Shopping": "Mua sắm",
        "Ordering": "Đặt hàng",
        "Shipping": "Vận chuyển",
        "Invoices": "Hóa đơn",
        "Inventory": "Kho hàng",
        "Banking": "Ngân hàng",
        "Accounting": "Kế toán",
        "Investments": "Đầu tư",
        "Taxes": "Thuế",
        "Financial": "Tài chính",
        "Property": "Bất động sản",
        "Meetings": "Họp ban",
        "Quality": "Chất lượng",
        "Manufacturing": "Sản xuất",
        "Product Dev": "Phát triển sản phẩm",
        "Restaurants": "Nhà hàng",
        "Cooking": "Nấu ăn",
        "Events": "Sự kiện",
        "Travel": "Du lịch",
        "Airlines": "Hàng không",
        "Trains": "Tàu hỏa",
        "Hotels": "Khách sạn",
        "Car Rentals": "Thuê xe",
        "Movies": "Phim ảnh",
        "Theater": "Nhà hát",
        "Music": "Âm nhạc",
        "Media": "Truyền thông",
        "Doctor": "Bác sĩ",
        "Dentist": "Nha khoa",
        "Health": "Sức khỏe",
        "Hospitals": "Bệnh viện",
    ]

    static func vietnameseName(for category: String) -> String {
        categoryNames[category] ?? category
    }

    /// Nối hậu tố "- ngày tạo" vào tên bộ, vd "100 từ khởi đầu - 01/07/2026".
    static func nameWithDate(_ base: String, date: Date = .now) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.dateFormat = "dd/MM/yyyy"
        return "\(base) - \(formatter.string(from: date))"
    }

    /// Bộ theo từng chủ đề TOEIC.
    static var categoryTemplates: [StudySetTemplate] {
        let grouped = Dictionary(grouping: ToeicVocabularyData.allWords) { $0.category }
        return grouped
            .map { category, words in
                StudySetTemplate(
                    id: "cat-\(category)",
                    name: vietnameseName(for: category),
                    detail: "\(words.count) từ • chủ đề TOEIC",
                    iconName: "folder.fill",
                    words: words
                )
            }
            .sorted { $0.name < $1.name }
    }

    /// Bộ curated theo kích thước (lấy N từ đầu của toàn bộ kho).
    static var curatedTemplates: [StudySetTemplate] {
        let all = ToeicVocabularyData.allWords
        func firstN(_ n: Int) -> [ToeicWord] { Array(all.prefix(n)) }
        return [
            StudySetTemplate(
                id: "core-100",
                name: "100 từ khởi đầu",
                detail: "100 từ TOEIC thiết yếu nhất",
                iconName: "1.circle.fill",
                words: firstN(100)
            ),
            StudySetTemplate(
                id: "core-200",
                name: "200 từ cốt lõi",
                detail: "200 từ TOEIC quan trọng",
                iconName: "2.circle.fill",
                words: firstN(200)
            ),
            StudySetTemplate(
                id: "core-all",
                name: "Toàn bộ từ TOEIC",
                detail: "\(all.count) từ trên mọi chủ đề",
                iconName: "infinity.circle.fill",
                words: all
            ),
        ]
    }

    /// Tạo một `StudySet` mới từ template và chèn vào ngữ cảnh dữ liệu.
    @discardableResult
    static func createSet(from template: StudySetTemplate, ownerUserID: String, in context: ModelContext) -> StudySet {
        let set = StudySet(
            name: nameWithDate(template.name),
            detail: template.detail,
            iconName: template.iconName,
            isFromBuiltIn: true,
            ownerUserID: ownerUserID
        )
        context.insert(set)
        for word in template.words {
            let card = FlashCard(
                english: word.english,
                vietnamese: word.vietnamese,
                phonetic: word.phonetic,
                category: word.category,
                example: word.example,
                isFromBuiltIn: true
            )
            context.insert(card)
            // Gán quan hệ SAU khi cả hai đã ở trong context để inverse (set.cards) được thiết lập đúng.
            card.studySet = set
        }
        // Lưu tường minh để @Query ở StudySetListView refresh ngay khi đóng sheet.
        try? context.save()
        return set
    }
}
