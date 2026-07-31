import SwiftUI
import SwiftData

/// Phiên học cho một bộ từ vựng: dựng hàng đợi 6 mới + 4 cần ôn (hoặc ôn dồn),
/// hiển thị từng thẻ với 4 nút (Khó / Trung bình / Dễ / Đã thuộc).
struct StudySessionView: View {
    let studySet: StudySet

    @Environment(\.modelContext) private var modelContext
    @Environment(\.deps) private var deps
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var progressStore: ProgressStore

    @State private var queue: [FlashCard] = []
    @State private var currentIndex = 0
    @State private var reviewedCount = 0
    @State private var masteredCount = 0
    @State private var cardID = UUID()
    @State private var sessionComplete = false
    @State private var sessionStart: Date?

    /// Trần thời gian ghi nhận cho một phiên (chống giá trị bất thường, vd để app mở qua đêm).
    private static let maxSessionSeconds = 2 * 60 * 60

    // Tự phát âm khi lật thẻ + chiều học (Anh→Việt / Việt→Anh), nhớ lựa chọn giữa các phiên
    @AppStorage("flashcardAutoSpeak") private var autoSpeak = true
    @AppStorage("flashcardDirection") private var directionRaw = StudyDirection.enToVi.rawValue

    private var direction: StudyDirection {
        StudyDirection(rawValue: directionRaw) ?? .enToVi
    }

    var body: some View {
        VStack(spacing: 0) {
            if queue.isEmpty {
                emptyView
            } else if sessionComplete {
                sessionCompleteView
            } else {
                progressHeader
                FlashCardView(
                    card: queue[currentIndex],
                    direction: direction,
                    onDifficulty: { difficulty in
                        queue[currentIndex].mark(difficulty)
                        reviewedCount += 1
                        nextCard()
                    },
                    onMastered: {
                        queue[currentIndex].markMastered()
                        masteredCount += 1
                        nextCard()
                    }
                )
                .id(cardID)
                .padding()
                .readableWidth()
                .frame(maxHeight: .infinity)
            }
        }
        .navigationTitle(studySet.name)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear {
            if queue.isEmpty && !sessionComplete { startSession() }
            if sessionStart == nil { sessionStart = .now }
        }
        .onDisappear { flushStudyTime() }
        // Đổi chiều học giữa chừng: dựng lại thẻ hiện tại về mặt trước để giữ luật "lật rồi mới chấm"
        .onChange(of: directionRaw) { cardID = UUID() }
    }

    // MARK: - Header
    private var progressHeader: some View {
        VStack(spacing: 0) {
            let progress = queue.isEmpty ? 0 : Double(currentIndex) / Double(queue.count)
            ProgressView(value: progress)
                .tint(.accentColor)

            HStack {
                Text("\(currentIndex + 1)/\(queue.count)")
                    .font(.caption.bold())

                Spacer()

                // Chọn chiều học: đổi giữa Anh→Việt và Việt→Anh
                Menu {
                    Picker("Chiều học", selection: $directionRaw) {
                        ForEach(StudyDirection.allCases, id: \.rawValue) { dir in
                            Text(dir.label).tag(dir.rawValue)
                        }
                    }
                } label: {
                    Label(direction.label, systemImage: "arrow.left.arrow.right")
                        .font(.caption)
                }
                .fixedSize()

                // Bật/tắt tự phát âm khi lật thẻ
                Button {
                    autoSpeak.toggle()
                } label: {
                    Image(systemName: autoSpeak ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .foregroundStyle(autoSpeak ? Color.accentColor : Color.secondary)
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .help(autoSpeak ? "Tắt tự phát âm khi lật thẻ" : "Bật tự phát âm khi lật thẻ")
                .accessibilityLabel(autoSpeak ? "Tự phát âm: bật" : "Tự phát âm: tắt")

                Label("\(masteredCount)", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
                    .font(.caption)
            }
            .padding(.horizontal)
            .padding(.vertical, 6)
        }
    }

    // MARK: - States
    private var emptyView: some View {
        ContentUnavailableView {
            Label("Không có từ để học", systemImage: "checkmark.circle")
        } description: {
            Text("Bộ này chưa có từ mới hoặc từ cần ôn. Quay lại sau nhé!")
        } actions: {
            Button("Quay lại") { dismiss() }
                .buttonStyle(.borderedProminent)
        }
        .frame(maxHeight: .infinity)
    }

    private var sessionCompleteView: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "party.popper.fill")
                .font(.largeTitle)
                .imageScale(.large)
                .foregroundStyle(.orange)
            Text("Hoàn thành phiên học!")
                .font(.title2.bold())

            HStack(spacing: 30) {
                statBlock("\(reviewedCount)", "Đã ôn", .blue)
                statBlock("\(masteredCount)", "Đã thuộc", .green)
            }

            VStack(spacing: 10) {
                Button("Học tiếp") { startSession() }
                    .buttonStyle(.borderedProminent)
                Button("Xong") { dismiss() }
                    .buttonStyle(.bordered)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func statBlock(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack {
            Text(value).font(.title.bold()).foregroundStyle(color)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: - Session control
    private func startSession() {
        queue = StudySessionBuilder.buildQueue(from: studySet.cards)
        currentIndex = 0
        reviewedCount = 0
        masteredCount = 0
        sessionComplete = false
        cardID = UUID()
    }

    private func nextCard() {
        // Ghi lại kết quả SRS vừa cập nhật trên thẻ — qua repo để view không tự gọi
        // `modelContext.save()`.
        deps.makeFlashCardRepository(modelContext).save()
        if currentIndex + 1 >= queue.count {
            sessionComplete = true
            // Chốt thời gian ngay khi xong phiên, rồi mở lại mốc cho trường hợp bấm "Học tiếp".
            flushStudyTime()
            sessionStart = .now
        } else {
            currentIndex += 1
            cardID = UUID()
        }
    }

    /// Ghi nhận thời gian học thẻ vào `ProgressStore` để chuỗi ngày và thống kê tính cả Flash Cards
    /// (trước đây chỉ Luyện nghe ghi nhận, học thẻ cả ngày vẫn ra chuỗi 0 ngày).
    ///
    /// Chỉ ghi `seconds`; `sentences` để 0 vì đó là đơn vị của bài nghe — giống cách
    /// `ListeningLessonDetailView` ghi thời gian nghe.
    private func flushStudyTime() {
        guard let start = sessionStart else { return }
        sessionStart = nil
        let seconds = min(max(Int(Date.now.timeIntervalSince(start)), 0), Self.maxSessionSeconds)
        guard seconds > 0 else { return }
        progressStore.recordActivity(sentences: 0, seconds: seconds)
    }
}
