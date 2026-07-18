import SwiftUI
import SwiftData
#if os(iOS)
import UIKit
#endif

enum ListeningDetailMode: String, CaseIterable {
    case listen = "Nghe"
    case dictation = "Chép chính tả"
    case shadowing = "Shadowing"
}

/// Chi tiết một bài nghe: chế độ Nghe (phát toàn bài / từng câu, có transcript) và
/// chế độ Chép chính tả (nghe từng câu, gõ lại, chấm theo từ).
struct ListeningLessonDetailView: View {
    let lessonID: String

    @State private var detail: ListeningLessonDetail?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var mode: ListeningDetailMode = .listen
    /// Vị trí (sentence.position) các câu để seed phiên shadowing khi bắc cầu từ Chép chính tả.
    @State private var shadowingInitialPositions: [Int]?

    @EnvironmentObject private var store: ListeningStore

    var body: some View {
        Group {
            if let detail {
                content(detail)
            } else if isLoading {
                ProgressView("Đang tải bài học...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                emptyView
            }
        }
        .navigationTitle(detail?.title ?? "Bài học")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task {
            await load()
        }
    }

    private func content(_ detail: ListeningLessonDetail) -> some View {
        VStack(spacing: 0) {
            Picker("Chế độ", selection: $mode) {
                ForEach(ListeningDetailMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding()

            switch mode {
            case .listen:
                ListenModeView(detail: detail)
            case .dictation:
                DictationModeView(detail: detail, onShadowingRequest: { positions in
                    shadowingInitialPositions = positions
                    mode = .shadowing
                })
            case .shadowing:
                ShadowingModeView(detail: detail, initialPositions: shadowingInitialPositions)
            }
        }
        // Khi rời khỏi Shadowing (đổi mode thủ công), bỏ danh sách câu bắc cầu để lần sau
        // vào Shadowing bằng picker sẽ luyện toàn bài thay vì lặp lại các câu cũ.
        .onChange(of: mode) { _, newMode in
            if newMode != .shadowing {
                shadowingInitialPositions = nil
            }
        }
    }

    private var emptyView: some View {
        ContentUnavailableView {
            Label("Không tải được bài học", systemImage: "wifi.slash")
        } description: {
            Text(errorMessage ?? "Kiểm tra kết nối và thử lại.")
        } actions: {
            Button("Thử lại") { Task { await load() } }
                .buttonStyle(.borderedProminent)
        }
        .frame(maxHeight: .infinity)
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        let result = await store.fetchLessonDetail(id: lessonID)
        if let fetchedDetail = result.detail {
            detail = fetchedDetail
        } else {
            errorMessage = result.error
        }
    }
}

// MARK: - Listen mode

private struct ListenModeView: View {
    let detail: ListeningLessonDetail

    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var progressStore: ProgressStore
    @StateObject private var player = ListeningAudioPlayer()
    @State private var showTranscript = true
    @State private var playingSentencePosition: Int?
    @State private var loopSentence = false
    @State private var isDraggingSlider = false
    @State private var sliderValue: Double = 0
    @State private var sessionStart: Date?

    var body: some View {
        VStack(spacing: 0) {
            fullAudioBar
                .padding()
                .readableWidth()
            Divider()

            controlsBar
                .padding(.horizontal)
                .padding(.top, 8)
                .readableWidth()

            List {
                Section {
                    ForEach(detail.sentences) { sentence in
                        sentenceRow(sentence)
                    }
                }
                if !detail.vocab.isEmpty {
                    Section("Từ vựng") {
                        ForEach(detail.vocab) { vocab in
                            vocabRow(vocab)
                        }
                        addAllVocabButton
                    }
                }
            }
            #if os(macOS)
            .listStyle(.inset(alternatesRowBackgrounds: true))
            #endif
        }
        .onAppear {
            sessionStart = .now
            player.nowPlayingTitle = detail.title
            if UserDefaults.standard.bool(forKey: "listeningAutoPlay"), player.currentURLString == nil {
                playingSentencePosition = nil
                player.play(urlString: detail.fullAudioURL)
            }
        }
        .onDisappear {
            player.stop()
            // Ghi thời gian ở chế độ Nghe (0 câu), có trần chống giá trị bất thường.
            if let start = sessionStart {
                sessionStart = nil
                let seconds = min(max(Int(Date.now.timeIntervalSince(start)), 0), 2 * 60 * 60)
                if seconds > 0 {
                    progressStore.recordActivity(sentences: 0, seconds: seconds)
                }
            }
        }
        .onChange(of: loopSentence) { _, newValue in
            player.loopEnabled = newValue
        }
    }

    private var controlsBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Toggle("Hiện lời thoại", isOn: $showTranscript)
                Spacer()
                speedMenu
            }
            HStack {
                Toggle("Lặp câu", isOn: $loopSentence)
                    .toggleStyle(.switch)
                Spacer()
            }
        }
    }

    private var speedMenu: some View {
        Menu {
            ForEach([0.5, 0.75, 1.0, 1.25, 1.5], id: \.self) { rate in
                Button {
                    player.playbackRate = Float(rate)
                } label: {
                    if player.playbackRate == Float(rate) {
                        Label(speedLabel(rate), systemImage: "checkmark")
                    } else {
                        Text(speedLabel(rate))
                    }
                }
            }
        } label: {
            Label(speedLabel(Double(player.playbackRate)), systemImage: "speedometer")
                .font(.caption.weight(.medium))
        }
    }

    private func speedLabel(_ rate: Double) -> String {
        "\(rate == rate.rounded() ? String(format: "%.0fx", rate) : String(format: "%.2gx", rate))"
    }

    private var isPlayingFullAudio: Bool { player.currentURLString == detail.fullAudioURL }

    private var fullAudioBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 16) {
                Button {
                    if isPlayingFullAudio {
                        player.togglePlayPause()
                    } else {
                        playingSentencePosition = nil
                        player.play(urlString: detail.fullAudioURL)
                    }
                } label: {
                    Image(systemName: (player.isPlaying) ? "pause.circle.fill" : "play.circle.fill")
                        .font(.largeTitle)
                        .imageScale(.large)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(player.isPlaying ? "Tạm dừng" : "Phát")
                // Chỉ ở chế độ Nghe (không có TextField), an toàn để dùng Space làm phím tắt phát/dừng.
                .keyboardShortcut(.space, modifiers: [])

                VStack(alignment: .leading, spacing: 2) {
                    Text("Nghe toàn bài")
                        .font(.subheadline.weight(.semibold))
                    Text(detail.contentType.label)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            if isPlayingFullAudio {
                seekBar
            }
        }
        .padding(12)
        .cardBackground()
    }

    private var seekBar: some View {
        VStack(spacing: 4) {
            HStack(spacing: 12) {
                Button {
                    player.skip(by: -5)
                } label: {
                    Image(systemName: "gobackward.5")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tua lại 5 giây")

                Slider(
                    value: Binding(
                        get: { isDraggingSlider ? sliderValue : player.currentTime },
                        set: { sliderValue = $0 }
                    ),
                    in: 0...max(player.duration, 0.1),
                    onEditingChanged: { editing in
                        if editing {
                            isDraggingSlider = true
                            sliderValue = player.currentTime
                        } else {
                            player.seek(to: sliderValue)
                            isDraggingSlider = false
                        }
                    }
                )

                Button {
                    player.skip(by: 5)
                } label: {
                    Image(systemName: "goforward.5")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tua tới 5 giây")
            }

            HStack {
                Text(formatTime(isDraggingSlider ? sliderValue : player.currentTime))
                Spacer()
                Text(formatTime(player.duration))
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    private func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds.rounded())
        let minutes = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", minutes, secs)
    }

    private func sentenceRow(_ sentence: ListeningSentence) -> some View {
        let isPlayingThis = player.isPlaying && playingSentencePosition == sentence.position
        return Button {
            playingSentencePosition = sentence.position
            player.loopEnabled = loopSentence
            player.play(urlString: sentence.audioURL) {
                if !loopSentence {
                    playingSentencePosition = nil
                }
            }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: isPlayingThis ? "pause.circle.fill" : "play.circle")
                    .foregroundStyle(.tint)
                    .font(.title3)
                    .accessibilityLabel(isPlayingThis ? "Tạm dừng câu" : "Phát câu")

                VStack(alignment: .leading, spacing: 4) {
                    if detail.contentType == .conversation, let speaker = detail.speaker(for: sentence.speakerTag) {
                        Text(speakerLabel(speaker))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    if showTranscript {
                        Text(sentence.textDisplay)
                            .font(.body)
                            .foregroundStyle(.primary)
                    } else {
                        Text("Câu \(sentence.position)")
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
        }
        .buttonStyle(.plain)
        .padding(.vertical, 4)
    }

    private func speakerLabel(_ speaker: ListeningSpeaker) -> String {
        var parts = [speaker.tag]
        if let role = speaker.role { parts.append(role) }
        return parts.joined(separator: " • ")
    }

    private func vocabRow(_ vocab: ListeningVocab) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(vocab.word).font(.body.weight(.medium))
                    if let phonetic = vocab.phonetic, !phonetic.isEmpty {
                        Text(phonetic)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Text(vocab.meaningVi)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VocabAddButton(vocab: vocab, modelContext: modelContext)
        }
    }

    private var addAllVocabButton: some View {
        Button {
            VocabFlashcardHelper.addAll(detail.vocab, modelContext: modelContext)
        } label: {
            Label("Thêm tất cả vào Flash Cards", systemImage: "plus.rectangle.on.folder")
        }
        .buttonStyle(.plain)
        .foregroundStyle(.tint)
    }

}

// MARK: - Vocab -> Flashcard sharing helpers

/// Tên bộ Flash Cards dùng chung cho từ vựng gom được khi luyện nghe. Cố định để tìm-hoặc-tạo
/// cùng một bộ giữa các phiên học khác nhau.
enum VocabFlashcardHelper {
    static let studySetName = "Từ vựng luyện nghe"

    static func findOrCreateStudySet(modelContext: ModelContext) -> StudySet {
        let name = studySetName
        let descriptor = FetchDescriptor<StudySet>(predicate: #Predicate { $0.name == name })
        if let existing = try? modelContext.fetch(descriptor).first {
            return existing
        }
        let set = StudySet(
            name: studySetName,
            detail: "Từ vựng gom từ các bài luyện nghe",
            iconName: "headphones",
            ownerUserID: AuthService.shared.userID ?? ""
        )
        modelContext.insert(set)
        return set
    }

    static func isAdded(_ vocab: ListeningVocab, modelContext: ModelContext) -> Bool {
        let name = studySetName
        let word = vocab.word.lowercased()
        let descriptor = FetchDescriptor<StudySet>(predicate: #Predicate { $0.name == name })
        guard let set = try? modelContext.fetch(descriptor).first else { return false }
        return set.cards.contains { $0.english.lowercased() == word }
    }

    static func add(_ vocab: ListeningVocab, modelContext: ModelContext) {
        let set = findOrCreateStudySet(modelContext: modelContext)
        let word = vocab.word.lowercased()
        guard !set.cards.contains(where: { $0.english.lowercased() == word }) else { return }
        let card = FlashCard(english: vocab.word, vietnamese: vocab.meaningVi, phonetic: vocab.phonetic ?? "")
        modelContext.insert(card)
        card.studySet = set
        try? modelContext.save()
    }

    static func addAll(_ vocabList: [ListeningVocab], modelContext: ModelContext) {
        let set = findOrCreateStudySet(modelContext: modelContext)
        let existingWords = Set(set.cards.map { $0.english.lowercased() })
        for vocab in vocabList where !existingWords.contains(vocab.word.lowercased()) {
            let card = FlashCard(english: vocab.word, vietnamese: vocab.meaningVi, phonetic: vocab.phonetic ?? "")
            modelContext.insert(card)
            card.studySet = set
        }
        try? modelContext.save()
    }

    /// Đã có FlashCard cho một từ tiếng Anh bất kỳ (không nhất thiết thuộc `detail.vocab`) chưa.
    static func isWordAdded(_ english: String, modelContext: ModelContext) -> Bool {
        let name = studySetName
        let lower = english.lowercased()
        let descriptor = FetchDescriptor<StudySet>(predicate: #Predicate { $0.name == name })
        guard let set = try? modelContext.fetch(descriptor).first else { return false }
        return set.cards.contains { $0.english.lowercased() == lower }
    }

    /// Thêm một từ tiếng Anh tuỳ ý (kèm nghĩa đã tra) vào bộ Flash Cards dùng chung.
    static func addWord(english: String, vietnamese: String, phonetic: String = "", modelContext: ModelContext) {
        let set = findOrCreateStudySet(modelContext: modelContext)
        let lower = english.lowercased()
        guard !set.cards.contains(where: { $0.english.lowercased() == lower }) else { return }
        let card = FlashCard(english: english, vietnamese: vietnamese, phonetic: phonetic)
        modelContext.insert(card)
        card.studySet = set
        try? modelContext.save()
    }
}

/// Nút thêm 1 từ vựng vào Flash Cards; hiển thị dấu tick nếu đã có sẵn trong bộ.
struct VocabAddButton: View {
    let vocab: ListeningVocab
    let modelContext: ModelContext

    var body: some View {
        if VocabFlashcardHelper.isAdded(vocab, modelContext: modelContext) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
        } else {
            Button {
                VocabFlashcardHelper.add(vocab, modelContext: modelContext)
            } label: {
                Image(systemName: "plus.circle")
                    .foregroundStyle(.tint)
            }
            .buttonStyle(.plain)
        }
    }
}
