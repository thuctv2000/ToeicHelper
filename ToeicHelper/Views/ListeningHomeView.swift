import SwiftUI

/// Màn gốc của tab Nghe & Chép chính tả: lưới các chủ đề (topic) kèm số bài học,
/// có chip lọc theo cấp độ. Local-first: hiển thị cache ngay, làm mới ngầm từ backend.
struct ListeningHomeView: View {
    @StateObject private var store = ListeningStore.shared
    @ObservedObject private var progressStore = ProgressStore.shared
    @State private var selectedLevel: ListeningLevel?
    @State private var showStats = false
    @State private var showPracticeTest = false

    private let columns = [GridItem(.adaptive(minimum: 160, maximum: 220), spacing: 12)]

    var body: some View {
        Group {
            if store.topics.isEmpty && store.isLoadingTopics {
                ProgressView("Đang tải chủ đề...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if store.topics.isEmpty {
                emptyView
            } else {
                ScrollView {
                    VStack(spacing: 12) {
                        statsEntryCard
                        practiceTestButton
                    }
                    .padding(.horizontal)
                    .padding(.top, 8)

                    continueLearningSection

                    levelFilterBar
                        .padding(.horizontal)
                        .padding(.top, 8)

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(store.topics) { topic in
                            NavigationLink(value: topic) {
                                topicCard(topic)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding()
                }
            }
        }
        .navigationTitle("Nghe & Chép chính tả")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .navigationDestination(for: ListeningTopic.self) { topic in
            ListeningLessonListView(topic: topic.topic, initialLevel: selectedLevel)
        }
        .navigationDestination(for: LessonProgress.self) { record in
            ListeningLessonDetailView(lessonID: record.lessonID)
        }
        .navigationDestination(isPresented: $showStats) {
            ListeningStatsView()
        }
        .navigationDestination(isPresented: $showPracticeTest) {
            PracticeTestView()
        }
        .task {
            await store.loadTopics()
        }
        .refreshable {
            await store.loadTopics(forceRefresh: true)
        }
        .overlay(alignment: .top) {
            if let message = store.topicsErrorMessage {
                offlineBanner(message)
            }
        }
    }

    /// Card nhỏ đầu màn: streak hiện tại + số câu đã chép trong tuần này. Bấm vào mở ListeningStatsView.
    private var statsEntryCard: some View {
        Button {
            showStats = true
        } label: {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text("🔥")
                        Text("\(progressStore.currentStreak) ngày")
                            .font(.headline)
                    }
                    Text("\(sentencesThisWeek) câu tuần này")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    private var practiceTestButton: some View {
        Button {
            showPracticeTest = true
        } label: {
            HStack {
                Image(systemName: "shuffle")
                Text("Kiểm tra ngẫu nhiên")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
            }
            .padding(14)
            .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
            .foregroundStyle(Color.accentColor)
        }
        .buttonStyle(.plain)
    }

    private var sentencesThisWeek: Int {
        progressStore.last7DaysSentenceCounts().reduce(0) { $0 + $1.sentences }
    }

    // MARK: - Tiếp tục học

    private var continueLearningLessons: [LessonProgress] {
        progressStore.recentUnfinishedLessons(limit: 5)
    }

    /// Dải card cuộn ngang các bài học dở dang gần đây nhất; bấm vào mở lại bài học.
    @ViewBuilder
    private var continueLearningSection: some View {
        let lessons = continueLearningLessons
        if !lessons.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Tiếp tục học")
                    .font(.headline)
                    .padding(.horizontal)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(lessons, id: \.lessonID) { record in
                            NavigationLink(value: record) {
                                continueLearningCard(record)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                }
            }
            .padding(.top, 12)
        }
    }

    private func continueLearningCard(_ record: LessonProgress) -> some View {
        let ratio = record.totalSentences > 0
            ? min(1.0, Double(record.completedSentences) / Double(record.totalSentences))
            : 0
        return VStack(alignment: .leading, spacing: 6) {
            Text(record.lessonTitle ?? "Bài học #\(record.lessonID)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.leading)

            if let topic = record.topic {
                Text(ListeningTopicCatalog.info(for: topic).displayName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.secondary.opacity(0.15))
                    Capsule().fill(Color.accentColor)
                        .frame(width: geo.size.width * ratio)
                }
            }
            .frame(height: 4)

            Text("\(record.completedSentences)/\(record.totalSentences) câu")
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(width: 190, height: 110, alignment: .topLeading)
        .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
    }

    private var levelFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                levelChip(nil, label: "Tất cả")
                ForEach(ListeningLevel.allCases) { level in
                    levelChip(level, label: level.label)
                }
            }
        }
    }

    private func levelChip(_ level: ListeningLevel?, label: String) -> some View {
        Button {
            selectedLevel = level
        } label: {
            Text(label)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    selectedLevel == level ? Color.accentColor : Color.secondary.opacity(0.15),
                    in: Capsule()
                )
                .foregroundStyle(selectedLevel == level ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    private func topicCard(_ topic: ListeningTopic) -> some View {
        let info = ListeningTopicCatalog.info(for: topic.topic)
        let completedCount = progressStore.completedLessonCount(inTopic: topic.topic)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                Image(systemName: info.systemImage)
                    .font(.title2)
                    .foregroundStyle(info.tint)
                Spacer()
                if completedCount > 0 {
                    Text("\(completedCount) bài ✓")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.green.opacity(0.15), in: Capsule())
                        .foregroundStyle(.green)
                }
            }
            Text(info.displayName)
                .font(.headline)
                .foregroundStyle(.primary)
            Text(topic.contentType.label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text("\(topic.lessonCount) bài")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
    }

    private var emptyView: some View {
        ContentUnavailableView {
            Label("Không có dữ liệu", systemImage: "wifi.slash")
        } description: {
            Text(store.topicsErrorMessage ?? "Không tải được danh sách chủ đề. Kiểm tra kết nối và thử lại.")
        } actions: {
            Button("Thử lại") {
                Task { await store.loadTopics(forceRefresh: true) }
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxHeight: .infinity)
    }

    private func offlineBanner(_ message: String) -> some View {
        Text(message)
            .font(.caption)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.thinMaterial, in: Capsule())
            .padding(.top, 6)
    }
}

#Preview {
    NavigationStack {
        ListeningHomeView()
    }
}
