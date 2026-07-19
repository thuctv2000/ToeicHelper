import SwiftUI

/// Một trang giới thiệu trong onboarding.
private struct OnboardingPage {
    let systemImage: String
    let title: String
    let description: String
    let tint: Color
}

/// Màn giới thiệu app hiển thị một lần khi mở app lần đầu.
struct OnboardingView: View {
    let onFinish: () -> Void

    @State private var pageIndex = 0

    private let pages: [OnboardingPage] = [
        OnboardingPage(
            systemImage: "headphones",
            title: "Luyện nghe & chép chính tả",
            description: "Hơn 500 bài nghe theo chủ đề thực tế, giúp bạn luyện phản xạ nghe TOEIC mỗi ngày.",
            tint: .blue
        ),
        OnboardingPage(
            systemImage: "rectangle.stack.fill",
            title: "Flashcard ôn từ vựng",
            description: "Ôn tập từ vựng theo phương pháp lặp lại ngắt quãng (spaced repetition) để nhớ lâu hơn.",
            tint: .purple
        ),
        OnboardingPage(
            systemImage: "flame.fill",
            title: "Theo dõi streak & tiến độ",
            description: "Giữ chuỗi ngày học liên tục và xem thống kê tiến bộ của bạn theo từng ngày.",
            tint: .orange
        )
    ]

    var body: some View {
        VStack(spacing: 0) {
            skipBar

            #if os(iOS)
            TabView(selection: $pageIndex) {
                ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
                    pageView(page)
                        .tag(index)
                        .readableWidth()
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            #else
            pageView(pages[pageIndex])
                .frame(maxHeight: .infinity)
                .readableWidth()
            #endif

            actionButton
                .padding(.horizontal, 32)
                .padding(.bottom, 24)
                .readableWidth()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
    }

    private var skipBar: some View {
        HStack {
            Spacer()
            Button("Bỏ qua") {
                onFinish()
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .padding()
        }
    }

    private func pageView(_ page: OnboardingPage) -> some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: page.systemImage)
                .font(.system(size: 72))
                .foregroundStyle(page.tint)

            Text(page.title)
                .font(.title2.bold())
                .multilineTextAlignment(.center)

            Text(page.description)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var actionButton: some View {
        Button {
            if pageIndex < pages.count - 1 {
                withAnimation { pageIndex += 1 }
            } else {
                onFinish()
            }
        } label: {
            Text(pageIndex < pages.count - 1 ? "Tiếp tục" : "Bắt đầu học")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
    }
}

#Preview {
    OnboardingView(onFinish: {})
}
