import SwiftUI

/// Thông tin hiển thị cho một chủ đề nghe: tên tiếng Việt, icon SF Symbol và màu nhấn.
struct ListeningTopicInfo {
    let displayName: String
    let systemImage: String
    let tint: Color
}

/// Tra cứu tên tiếng Việt + icon + màu cho từng slug chủ đề (backend trả về slug tiếng Anh).
enum ListeningTopicCatalog {
    private static let catalog: [String: ListeningTopicInfo] = [
        "announcement": ListeningTopicInfo(displayName: "Thông báo", systemImage: "megaphone.fill", tint: .orange),
        "banking": ListeningTopicInfo(displayName: "Ngân hàng", systemImage: "banknote.fill", tint: .green),
        "commercial": ListeningTopicInfo(displayName: "Quảng cáo", systemImage: "tv.fill", tint: .pink),
        "customer-service": ListeningTopicInfo(displayName: "Chăm sóc khách hàng", systemImage: "headset", tint: .teal),
        "daily-life": ListeningTopicInfo(displayName: "Đời sống hàng ngày", systemImage: "house.fill", tint: .brown),
        "drills": ListeningTopicInfo(displayName: "Luyện chuyên đề", systemImage: "target", tint: .red),
        "education": ListeningTopicInfo(displayName: "Giáo dục", systemImage: "graduationcap.fill", tint: .indigo),
        "health": ListeningTopicInfo(displayName: "Sức khoẻ", systemImage: "cross.case.fill", tint: .red),
        "housing": ListeningTopicInfo(displayName: "Nhà ở", systemImage: "building.2.fill", tint: .brown),
        "instruction": ListeningTopicInfo(displayName: "Hướng dẫn", systemImage: "list.bullet.clipboard.fill", tint: .cyan),
        "news": ListeningTopicInfo(displayName: "Tin tức", systemImage: "newspaper.fill", tint: .blue),
        "office": ListeningTopicInfo(displayName: "Văn phòng", systemImage: "briefcase.fill", tint: .blue),
        "restaurant": ListeningTopicInfo(displayName: "Nhà hàng", systemImage: "fork.knife", tint: .orange),
        "shopping": ListeningTopicInfo(displayName: "Mua sắm", systemImage: "cart.fill", tint: .purple),
        "speech": ListeningTopicInfo(displayName: "Bài phát biểu", systemImage: "mic.fill", tint: .indigo),
        "telephone": ListeningTopicInfo(displayName: "Điện thoại", systemImage: "phone.fill", tint: .green),
        "tour": ListeningTopicInfo(displayName: "Tham quan", systemImage: "map.fill", tint: .mint),
        "traffic": ListeningTopicInfo(displayName: "Giao thông", systemImage: "car.fill", tint: .yellow),
        "travel": ListeningTopicInfo(displayName: "Du lịch", systemImage: "airplane", tint: .cyan),
        "voicemail": ListeningTopicInfo(displayName: "Hộp thư thoại", systemImage: "voicemail", tint: .purple),
        "weather": ListeningTopicInfo(displayName: "Thời tiết", systemImage: "cloud.sun.fill", tint: .yellow)
    ]

    /// Trả về thông tin hiển thị cho slug; nếu không có trong catalog thì dùng fallback chung.
    static func info(for slug: String) -> ListeningTopicInfo {
        catalog[slug.lowercased()] ?? fallback(for: slug)
    }

    private static func fallback(for slug: String) -> ListeningTopicInfo {
        ListeningTopicInfo(
            displayName: slug.replacingOccurrences(of: "-", with: " ").capitalized,
            systemImage: "text.bubble.fill",
            tint: .gray
        )
    }
}
