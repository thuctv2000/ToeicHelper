import SwiftUI

/// Nền "card" chuẩn hệ điều hành thay cho `Color.secondary.opacity(0.08)` thủ công:
/// trên iOS dùng `secondarySystemGroupedBackground` (đặt trên nền `systemGroupedBackground`),
/// trên macOS dùng vật liệu `.fill.tertiary` vì không có tương đương grouped background.
struct CardBackgroundModifier: ViewModifier {
    var cornerRadius: CGFloat = 12

    func body(content: Content) -> some View {
        #if os(iOS)
        content.background(
            Color(.secondarySystemGroupedBackground),
            in: .rect(cornerRadius: cornerRadius, style: .continuous)
        )
        #else
        content.background(
            .fill.tertiary,
            in: .rect(cornerRadius: cornerRadius, style: .continuous)
        )
        #endif
    }
}

extension View {
    /// Áp dụng nền card hệ thống (thay cho `Color.secondary.opacity(0.08)` + `RoundedRectangle`).
    func cardBackground(cornerRadius: CGFloat = 12) -> some View {
        modifier(CardBackgroundModifier(cornerRadius: cornerRadius))
    }
}

/// Nền màn hình dạng "grouped" chuẩn hệ thống (iOS: systemGroupedBackground; macOS: giữ nền mặc định).
struct ScreenBackgroundModifier: ViewModifier {
    func body(content: Content) -> some View {
        #if os(iOS)
        content.background(Color(.systemGroupedBackground))
        #else
        content
        #endif
    }
}

extension View {
    func screenBackground() -> some View {
        modifier(ScreenBackgroundModifier())
    }
}
