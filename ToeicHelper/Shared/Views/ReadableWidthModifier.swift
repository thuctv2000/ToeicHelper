import SwiftUI

/// Giới hạn chiều rộng nội dung để dễ đọc trên màn hình lớn (iPad, Mac), căn giữa theo chiều ngang.
/// Không ảnh hưởng iPhone vì màn hình vốn đã hẹp hơn `maxWidth`.
private struct ReadableWidthModifier: ViewModifier {
    var maxWidth: CGFloat

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: maxWidth)
            .frame(maxWidth: .infinity)
    }
}

extension View {
    /// Áp dụng chiều rộng đọc thoải mái (mặc định 700pt), căn giữa trên màn hình rộng.
    func readableWidth(maxWidth: CGFloat = 700) -> some View {
        modifier(ReadableWidthModifier(maxWidth: maxWidth))
    }
}
