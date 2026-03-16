import SwiftUI

struct FlashCardView: View {
    let card: FlashCard
    let onCorrect: () -> Void
    let onWrong: () -> Void

    @State private var isFlipped = false
    @State private var dragOffset: CGSize = .zero
    @State private var cardRotation: Double = 0

    var body: some View {
        ZStack {
            // Back side (Vietnamese)
            cardBack
                .rotation3DEffect(.degrees(isFlipped ? 0 : -180), axis: (x: 0, y: 1, z: 0))
                .opacity(isFlipped ? 1 : 0)

            // Front side (English)
            cardFront
                .rotation3DEffect(.degrees(isFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
                .opacity(isFlipped ? 0 : 1)
        }
        .offset(x: dragOffset.width)
        .rotationEffect(.degrees(Double(dragOffset.width / 20)))
        .gesture(swipeGesture)
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: dragOffset)
        .animation(.easeInOut(duration: 0.4), value: isFlipped)
        .onTapGesture {
            isFlipped.toggle()
        }
    }

    // MARK: - Front (English)
    private var cardFront: some View {
        VStack(spacing: 16) {
            Spacer()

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

            Spacer()

            levelBadge

            Text("Chạm để lật • Vuốt trái/phải để trả lời")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(.background)
                .shadow(color: .black.opacity(0.15), radius: 10, y: 5)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(swipeColor, lineWidth: abs(dragOffset.width) > 20 ? 3 : 0)
        )
        .overlay(alignment: .topLeading) {
            if dragOffset.width < -50 {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 50))
                    .foregroundStyle(.red)
                    .padding(20)
            }
        }
        .overlay(alignment: .topTrailing) {
            if dragOffset.width > 50 {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 50))
                    .foregroundStyle(.green)
                    .padding(20)
            }
        }
    }

    // MARK: - Back (Vietnamese)
    private var cardBack: some View {
        VStack(spacing: 16) {
            Spacer()

            Text(card.vietnamese)
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(.blue)
                .multilineTextAlignment(.center)

            Divider()
                .padding(.horizontal, 40)

            Text(card.english)
                .font(.title3)
                .foregroundStyle(.secondary)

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

            HStack(spacing: 40) {
                Button {
                    onWrong()
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 40))
                        Text("Chưa nhớ")
                            .font(.caption)
                    }
                    .foregroundStyle(.red)
                }
                .buttonStyle(.plain)

                Button {
                    SpeechService.shared.speak(card.english)
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "speaker.wave.2.circle.fill")
                            .font(.system(size: 40))
                        Text("Nghe")
                            .font(.caption)
                    }
                    .foregroundStyle(.blue)
                }
                .buttonStyle(.plain)

                Button {
                    onCorrect()
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 40))
                        Text("Đã nhớ")
                            .font(.caption)
                    }
                    .foregroundStyle(.green)
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(.background)
                .shadow(color: .black.opacity(0.15), radius: 10, y: 5)
        )
    }

    // MARK: - Level Badge
    private var levelBadge: some View {
        HStack(spacing: 6) {
            Text(card.levelLabel)
                .font(.caption.bold())
            Text("•")
            Text("Lv.\(card.level)")
                .font(.caption)
            if card.correctCount + card.wrongCount > 0 {
                Text("•")
                Text("\(Int(card.accuracy * 100))%")
                    .font(.caption)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(levelBadgeColor, in: Capsule())
    }

    private var levelBadgeColor: Color {
        switch card.level {
        case 0: return .gray
        case 1: return .red
        case 2: return .orange
        case 3: return .yellow
        case 4: return .blue
        case 5: return .green
        default: return .green
        }
    }

    // MARK: - Swipe
    private var swipeColor: Color {
        if dragOffset.width > 50 { return .green }
        if dragOffset.width < -50 { return .red }
        return .clear
    }

    private var swipeGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                dragOffset = value.translation
            }
            .onEnded { value in
                if value.translation.width > 100 {
                    withAnimation(.easeOut(duration: 0.3)) {
                        dragOffset.width = 500
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        onCorrect()
                    }
                } else if value.translation.width < -100 {
                    withAnimation(.easeOut(duration: 0.3)) {
                        dragOffset.width = -500
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        onWrong()
                    }
                } else {
                    dragOffset = .zero
                }
            }
    }
}
