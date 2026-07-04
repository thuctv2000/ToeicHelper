import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Chiều học của phiên flashcard: mặt trước hiện tiếng Anh (mặc định) hay tiếng Việt.
enum StudyDirection: String, CaseIterable {
    case enToVi
    case viToEn

    var label: String {
        switch self {
        case .enToVi: return "Anh → Việt"
        case .viToEn: return "Việt → Anh"
        }
    }
}

struct FlashCardView: View {
    let card: FlashCard
    var direction: StudyDirection = .enToVi
    let onDifficulty: (ReviewDifficulty) -> Void
    let onMastered: () -> Void

    @State private var isFlipped = false
    @State private var dragOffset: CGSize = .zero

    @AppStorage("flashcardAutoSpeak") private var autoSpeak = true

    var body: some View {
        ZStack {
            cardBack
                .rotation3DEffect(.degrees(isFlipped ? 0 : -180), axis: (x: 0, y: 1, z: 0))
                .opacity(isFlipped ? 1 : 0)

            cardFront
                .rotation3DEffect(.degrees(isFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
                .opacity(isFlipped ? 0 : 1)
        }
        .offset(x: dragOffset.width)
        .rotationEffect(.degrees(Double(dragOffset.width / 20)))
        .gesture(isFlipped ? swipeGesture : rubberBandGesture)
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: dragOffset)
        .animation(.easeInOut(duration: 0.4), value: isFlipped)
        .onTapGesture {
            isFlipped.toggle()
            // Tự phát âm từ tiếng Anh khi lật sang mặt sau (áp dụng cả hai chiều học)
            if isFlipped && autoSpeak {
                SpeechService.shared.speak(card.english)
            }
        }
    }

    // MARK: - Front
    private var cardFront: some View {
        VStack(spacing: 16) {
            Spacer()

            if direction == .enToVi {
                Text(card.english)
                    .font(.system(size: 32, weight: .bold))
                    .multilineTextAlignment(.center)

                if !card.phonetic.isEmpty {
                    Text(card.phonetic)
                        .font(.system(size: 18, design: .serif))
                        .foregroundStyle(.purple)
                }

                if !card.example.isEmpty {
                    Text(card.example)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
            } else {
                // Chiều Việt → Anh: chỉ hiện nghĩa tiếng Việt để người học nhớ lại từ tiếng Anh
                Text(card.vietnamese)
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(.blue)
                    .multilineTextAlignment(.center)
            }

            Spacer()

            Text("Chạm để lật thẻ trước khi chấm")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(cardBackground)
    }

    // MARK: - Back
    private var cardBack: some View {
        VStack(spacing: 14) {
            Spacer()

            if direction == .enToVi {
                Text(card.vietnamese)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.blue)
                    .multilineTextAlignment(.center)

                Divider().padding(.horizontal, 40)

                HStack(spacing: 8) {
                    Text(card.english)
                        .font(.title3)
                        .foregroundStyle(.secondary)
                    speakerButton
                }
            } else {
                HStack(spacing: 8) {
                    Text(card.english)
                        .font(.system(size: 28, weight: .bold))
                        .multilineTextAlignment(.center)
                    speakerButton
                }

                Divider().padding(.horizontal, 40)

                Text(card.vietnamese)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            if !card.phonetic.isEmpty {
                Text(card.phonetic)
                    .font(.system(size: 16, design: .serif))
                    .foregroundStyle(.purple)
            }

            if !card.example.isEmpty {
                Text(card.example)
                    .font(.subheadline)
                    .italic()
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            Spacer()

            // 3 nút độ khó
            HStack(spacing: 10) {
                difficultyButton("Khó", .hard, color: .red)
                difficultyButton("Trung bình", .medium, color: .orange)
                difficultyButton("Dễ", .easy, color: .green)
            }
            .padding(.horizontal, 12)

            // Nút đã thuộc
            Button {
                #if os(iOS)
                let generator = UINotificationFeedbackGenerator()
                generator.notificationOccurred(.success)
                #endif
                onMastered()
            } label: {
                Label("Đã thuộc", systemImage: "checkmark.seal.fill")
                    .font(.subheadline.bold())
            }
            .buttonStyle(.bordered)
            .tint(.green)
            .padding(.bottom, 18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(cardBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(swipeColor, lineWidth: abs(dragOffset.width) > 20 ? 3 : 0)
        )
        .overlay(alignment: .topLeading) {
            if dragOffset.width < -50 {
                swipeBadge("Khó", color: .red)
            }
        }
        .overlay(alignment: .topTrailing) {
            if dragOffset.width > 50 {
                swipeBadge("Dễ", color: .green)
            }
        }
    }

    private var speakerButton: some View {
        Button {
            SpeechService.shared.speak(card.english)
        } label: {
            Image(systemName: "speaker.wave.2.circle.fill")
                .font(.title3)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.blue)
    }

    private func difficultyButton(_ title: String, _ difficulty: ReviewDifficulty, color: Color) -> some View {
        Button {
            onDifficulty(difficulty)
        } label: {
            VStack(spacing: 3) {
                Text(title)
                    .font(.caption.bold())
                Text(card.intervalText(for: difficulty))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(color.opacity(0.5), lineWidth: 1)
            )
            .foregroundStyle(color)
        }
        .buttonStyle(.plain)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 20)
            .fill(.background)
            .shadow(color: .black.opacity(0.15), radius: 10, y: 5)
    }

    private func swipeBadge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.headline.bold())
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(color, in: Capsule())
            .padding(20)
    }

    // MARK: - Swipe
    private var swipeColor: Color {
        if dragOffset.width > 50 { return .green }
        if dragOffset.width < -50 { return .red }
        return .clear
    }

    private var swipeGesture: AnyGesture<Void> {
        AnyGesture(
            DragGesture()
                .onChanged { value in
                    dragOffset = value.translation
                }
                .onEnded { value in
                    if value.translation.width > 100 {
                        withAnimation(.easeOut(duration: 0.3)) { dragOffset.width = 500 }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            onDifficulty(.easy)
                        }
                    } else if value.translation.width < -100 {
                        withAnimation(.easeOut(duration: 0.3)) { dragOffset.width = -500 }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            onDifficulty(.hard)
                        }
                    } else {
                        dragOffset = .zero
                    }
                }
                .map { _ in () }
        )
    }

    /// Vuốt trên mặt trước chỉ tạo hiệu ứng đàn hồi nhẹ, không chấm điểm — bắt buộc lật thẻ trước.
    private var rubberBandGesture: AnyGesture<Void> {
        AnyGesture(
            DragGesture()
                .onChanged { value in
                    dragOffset = CGSize(width: value.translation.width / 4, height: 0)
                }
                .onEnded { _ in
                    dragOffset = .zero
                }
                .map { _ in () }
        )
    }
}
