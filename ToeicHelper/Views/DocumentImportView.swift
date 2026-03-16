import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct DocumentImportView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \FlashCard.english) private var existingCards: [FlashCard]

    @State private var showFilePicker = false
    @State private var isProcessing = false
    @State private var extractedText = ""
    @State private var detectedWords: [ToeicWord] = []
    @State private var selectedWords: Set<String> = []
    @State private var errorMessage: String?
    @State private var fileName: String?
    @State private var step: ImportStep = .selectFile

    enum ImportStep {
        case selectFile
        case processing
        case reviewWords
        case done
    }

    private var existingWordSet: Set<String> {
        Set(existingCards.map { $0.english.lowercased() })
    }

    private var newWordsOnly: [ToeicWord] {
        detectedWords.filter { !existingWordSet.contains($0.english.lowercased()) }
    }

    var body: some View {
        NavigationStack {
            Group {
                switch step {
                case .selectFile:
                    selectFileView
                case .processing:
                    processingView
                case .reviewWords:
                    reviewWordsView
                case .done:
                    doneView
                }
            }
            .navigationTitle("Nhập từ tài liệu")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if step != .done {
                        Button("Hủy") { dismiss() }
                    }
                }
            }
        }
        .fileImporter(
            isPresented: $showFilePicker,
            allowedContentTypes: [.pdf, .plainText, UTType("org.openxmlformats.wordprocessingml.document") ?? .data],
            allowsMultipleSelection: false
        ) { result in
            handleFileSelection(result)
        }
    }

    // MARK: - Step 1: Select File

    private var selectFileView: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 60))
                .foregroundStyle(.blue)

            Text("Nhập từ vựng từ tài liệu")
                .font(.title2.bold())

            Text("Chọn file PDF, Word (.docx) hoặc Text (.txt).\nHệ thống sẽ tự động phát hiện từ vựng TOEIC trong tài liệu.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            VStack(spacing: 12) {
                Button {
                    showFilePicker = true
                } label: {
                    Label("Chọn tài liệu", systemImage: "folder.badge.plus")
                        .frame(maxWidth: 250)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                HStack(spacing: 16) {
                    ForEach(["PDF", "DOCX", "TXT"], id: \.self) { format in
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.green)
                            Text(format)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
                    .font(.caption)
                    .padding()
            }

            Spacer()
        }
    }

    // MARK: - Step 2: Processing

    private var processingView: some View {
        VStack(spacing: 20) {
            Spacer()

            ProgressView()
                .controlSize(.large)

            Text("Đang xử lý tài liệu...")
                .font(.headline)

            if let fileName {
                Text(fileName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                Label("Trích xuất văn bản", systemImage: "doc.text")
                    .font(.caption)
                Label("Phân tích từ vựng (NLP)", systemImage: "brain")
                    .font(.caption)
                Label("Đối chiếu TOEIC", systemImage: "list.bullet.rectangle.portrait")
                    .font(.caption)
            }
            .foregroundStyle(.secondary)

            Spacer()
        }
    }

    // MARK: - Step 3: Review Words

    private var reviewWordsView: some View {
        VStack(spacing: 0) {
            // Stats bar
            HStack {
                VStack(alignment: .leading) {
                    Text("\(detectedWords.count) từ TOEIC phát hiện")
                        .font(.headline)
                    if !newWordsOnly.isEmpty {
                        Text("\(newWordsOnly.count) từ mới • \(detectedWords.count - newWordsOnly.count) đã có")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()

                Button(selectedWords.isEmpty ? "Chọn tất cả" : "Bỏ chọn") {
                    if selectedWords.isEmpty {
                        selectedWords = Set(newWordsOnly.map { $0.english })
                    } else {
                        selectedWords.removeAll()
                    }
                }
                .font(.caption)
            }
            .padding()

            Divider()

            if newWordsOnly.isEmpty {
                ContentUnavailableView {
                    Label("Không có từ mới", systemImage: "checkmark.seal.fill")
                } description: {
                    Text("Tất cả từ TOEIC trong tài liệu đã có trong bộ flashcard của bạn!")
                }
                .frame(maxHeight: .infinity)
            } else {
                List {
                    ForEach(groupedByCategory, id: \.0) { category, words in
                        Section(category) {
                            ForEach(words, id: \.english) { word in
                                wordRow(word)
                            }
                        }
                    }
                }
                #if os(macOS)
                .listStyle(.inset(alternatesRowBackgrounds: true))
                #endif
            }

            Divider()

            // Import button
            HStack {
                Text("\(selectedWords.count) từ đã chọn")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Nhập \(selectedWords.count) từ vào Flashcard") {
                    importSelectedWords()
                }
                .buttonStyle(.borderedProminent)
                .disabled(selectedWords.isEmpty)
            }
            .padding()
        }
    }

    private var groupedByCategory: [(String, [ToeicWord])] {
        let grouped = Dictionary(grouping: newWordsOnly) { $0.category }
        return grouped.sorted { $0.key < $1.key }
    }

    private func wordRow(_ word: ToeicWord) -> some View {
        HStack(spacing: 12) {
            Image(systemName: selectedWords.contains(word.english) ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(selectedWords.contains(word.english) ? .blue : .secondary)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(word.english)
                        .font(.body.bold())

                    if !word.phonetic.isEmpty {
                        Text(word.phonetic)
                            .font(.caption)
                            .foregroundStyle(.purple)
                    }
                }

                Text(word.vietnamese)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if !word.example.isEmpty {
                    Text(word.example)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .italic()
                }
            }

            Spacer()

            Button {
                SpeechService.shared.speak(word.english)
            } label: {
                Image(systemName: "speaker.wave.2")
                    .font(.caption)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.blue)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if selectedWords.contains(word.english) {
                selectedWords.remove(word.english)
            } else {
                selectedWords.insert(word.english)
            }
        }
    }

    // MARK: - Step 4: Done

    private var doneView: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 60))
                .foregroundStyle(.green)

            Text("Nhập thành công!")
                .font(.title2.bold())

            Text("Đã thêm \(selectedWords.count) từ vựng TOEIC vào bộ flashcard.")
                .foregroundStyle(.secondary)

            Button("Xong") {
                dismiss()
            }
            .buttonStyle(.borderedProminent)

            Spacer()
        }
    }

    // MARK: - Actions

    private func handleFileSelection(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            fileName = url.lastPathComponent
            processDocument(url: url)
        case .failure(let error):
            errorMessage = "Không thể chọn file: \(error.localizedDescription)"
        }
    }

    private func processDocument(url: URL) {
        step = .processing
        errorMessage = nil

        // Need to start accessing security-scoped resource
        let accessing = url.startAccessingSecurityScopedResource()

        Task {
            defer {
                if accessing {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                // Step 1: Extract text
                let text = try DocumentExtractor.extractText(from: url)

                guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    await MainActor.run {
                        errorMessage = "Không trích xuất được văn bản từ tài liệu. Có thể file là PDF dạng ảnh (scan)."
                        step = .selectFile
                    }
                    return
                }

                // Step 2: Detect TOEIC words
                let matches = VocabularyDetector.matchToeicWords(from: text)

                await MainActor.run {
                    extractedText = text
                    detectedWords = matches
                    // Auto-select all new words
                    let newWords = matches.filter { !existingWordSet.contains($0.english.lowercased()) }
                    selectedWords = Set(newWords.map { $0.english })
                    step = .reviewWords
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    step = .selectFile
                }
            }
        }
    }

    private func importSelectedWords() {
        let wordsToImport = newWordsOnly.filter { selectedWords.contains($0.english) }

        for word in wordsToImport {
            let card = FlashCard(
                english: word.english,
                vietnamese: word.vietnamese,
                phonetic: word.phonetic,
                category: word.category,
                example: word.example,
                isFromBuiltIn: false
            )
            modelContext.insert(card)
        }

        step = .done
    }
}
