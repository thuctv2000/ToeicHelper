import SwiftUI

/// Danh sách bài nghe của một chủ đề, phân trang, có chip lọc cấp độ.
struct ListeningLessonListView: View {
    let topic: String
    var initialLevel: ListeningLevel?

    @State private var selectedLevel: ListeningLevel?
    @State private var lessons: [ListeningLesson] = []
    @State private var page = 1
    @State private var total = 0
    @State private var isLoadingFirstPage = false
    @State private var isLoadingMore = false
    @State private var errorMessage: String?

    private let pageSize = 20
    private let store = ListeningStore.shared
    @ObservedObject private var progressStore = ProgressStore.shared

    init(topic: String, initialLevel: ListeningLevel? = nil) {
        self.topic = topic
        self.initialLevel = initialLevel
        _selectedLevel = State(initialValue: initialLevel)
    }

    var body: some View {
        Group {
            if lessons.isEmpty && isLoadingFirstPage {
                ProgressView("Đang tải bài học...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if lessons.isEmpty {
                emptyView
            } else {
                List {
                    Section {
                        levelFilterBar
                            .listRowInsets(EdgeInsets())
                            .listRowSeparator(.hidden)
                    }
                    Section {
                        ForEach(lessons) { lesson in
                            NavigationLink(value: lesson) {
                                lessonRow(lesson)
                            }
                        }
                        if lessons.count < total {
                            HStack {
                                Spacer()
                                if isLoadingMore {
                                    ProgressView()
                                } else {
                                    Text("Đang tải thêm...")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .onAppear { Task { await loadMore() } }
                                }
                                Spacer()
                            }
                        }
                    }
                }
                #if os(macOS)
                .listStyle(.inset(alternatesRowBackgrounds: true))
                #endif
            }
        }
        .navigationTitle(ListeningTopicCatalog.info(for: topic).displayName)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .navigationDestination(for: ListeningLesson.self) { lesson in
            ListeningLessonDetailView(lessonID: lesson.id)
        }
        .task {
            await reload()
        }
        .onChange(of: selectedLevel) {
            Task { await reload() }
        }
        .refreshable {
            await reload()
        }
        .overlay(alignment: .top) {
            if let errorMessage, !lessons.isEmpty {
                Text(errorMessage)
                    .font(.caption)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.thinMaterial, in: Capsule())
                    .padding(.top, 6)
            }
        }
    }

    private var levelFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                levelChip(nil, label: "Tất cả")
                ForEach(ListeningLevel.allCases) { level in
                    levelChip(level, label: level.label)
                }
            }
            .padding(.vertical, 6)
            .padding(.horizontal)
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

    private func lessonRow(_ lesson: ListeningLesson) -> some View {
        let progress = progressStore.progress(for: lesson.id)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(lesson.title)
                    .font(.body.weight(.medium))
                    .lineLimit(2)
                HStack(spacing: 8) {
                    levelBadge(lesson.level)
                    Label(lesson.durationText, systemImage: "clock")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Label("\(lesson.sentenceCount) câu", systemImage: "text.alignleft")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                if let progress, progress.totalSentences > 0 {
                    lessonProgressBar(progress, totalFallback: lesson.sentenceCount)
                }
            }
            Spacer()
        }
        .padding(.vertical, 2)
    }

    /// Thanh tiến độ x/N câu + điểm tốt nhất (nếu có) hiển thị dưới mỗi bài trong danh sách.
    private func lessonProgressBar(_ progress: LessonProgress, totalFallback: Int) -> some View {
        let total = progress.totalSentences > 0 ? progress.totalSentences : totalFallback
        let ratio = total > 0 ? min(1.0, Double(progress.completedSentences) / Double(total)) : 0
        return VStack(alignment: .leading, spacing: 2) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.secondary.opacity(0.15))
                    Capsule().fill(Color.accentColor)
                        .frame(width: geo.size.width * ratio)
                }
            }
            .frame(height: 4)

            HStack(spacing: 6) {
                Text("\(progress.completedSentences)/\(total) câu")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                if progress.bestScore > 0 {
                    Text("• Tốt nhất \(Int(progress.bestScore.rounded()))%")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.green)
                }
            }
        }
        .padding(.top, 2)
    }

    private func levelBadge(_ level: ListeningLevel) -> some View {
        Text(level.label)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(levelColor(level).opacity(0.18), in: Capsule())
            .foregroundStyle(levelColor(level))
    }

    private func levelColor(_ level: ListeningLevel) -> Color {
        switch level {
        case .beginner: return .green
        case .intermediate: return .orange
        case .advanced: return .red
        }
    }

    private var emptyView: some View {
        ContentUnavailableView {
            Label("Không có bài học", systemImage: "wifi.slash")
        } description: {
            Text(errorMessage ?? "Không tải được danh sách bài học cho chủ đề này.")
        } actions: {
            Button("Thử lại") { Task { await reload() } }
                .buttonStyle(.borderedProminent)
        }
        .frame(maxHeight: .infinity)
    }

    // MARK: - Loading

    private func reload() async {
        isLoadingFirstPage = true
        errorMessage = nil
        defer { isLoadingFirstPage = false }

        let result = await store.fetchLessons(topic: topic, level: selectedLevel, page: 1, pageSize: pageSize)
        if let fetchedPage = result.page {
            lessons = fetchedPage.items
            total = fetchedPage.total
            page = 1
        } else {
            errorMessage = result.error
        }
    }

    private func loadMore() async {
        guard !isLoadingMore, lessons.count < total else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }

        let nextPage = page + 1
        let result = await store.fetchLessons(topic: topic, level: selectedLevel, page: nextPage, pageSize: pageSize)
        if let fetchedPage = result.page {
            lessons.append(contentsOf: fetchedPage.items)
            total = fetchedPage.total
            page = nextPage
        }
    }
}

#Preview {
    NavigationStack {
        ListeningLessonListView(topic: "office")
    }
}
