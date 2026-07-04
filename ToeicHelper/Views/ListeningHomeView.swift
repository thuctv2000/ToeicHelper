import SwiftUI

/// Màn gốc của tab Nghe & Chép chính tả: lưới các chủ đề (topic) kèm số bài học,
/// có chip lọc theo cấp độ. Local-first: hiển thị cache ngay, làm mới ngầm từ backend.
struct ListeningHomeView: View {
    @StateObject private var store = ListeningStore.shared
    @ObservedObject private var progressStore = ProgressStore.shared
    @State private var selectedLevel: ListeningLevel?
    @State private var showStats = false
    @State private var showPracticeTest = false

    private let columns = [GridItem(.adaptive(minimum: 160), spacing: 12)]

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
        return VStack(alignment: .leading, spacing: 6) {
            Image(systemName: info.systemImage)
                .font(.title2)
                .foregroundStyle(info.tint)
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
