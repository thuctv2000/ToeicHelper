import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct DocumentImportView: View {
    /// Context của view cha (xem ghi chú ở AddBuiltInSetView).
    let modelContext: ModelContext
    let userID: String
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \FlashCard.english) private var existingCards: [FlashCard]

    @State private var showFilePicker = false
    @State private var isProcessing = false
    @State private var extractedText = ""
    @State private var detectedWords: [ToeicWord] = []
    @State private var pdfPairs: [VocabularyPair] = []
    @State private var selectedPdfWords: Set<String> = []
    @State private var selectedWords: Set<String> = []
    @State private var isPDFMode = false
    @State private var errorMessage: String?
    @State private var fileName: String?
    @State private var step: ImportStep = .selectFile

    private static let allowedTypes: [UTType] = {
        var types: [UTType] = [.pdf, .plainText]
        if let docx = UTType("org.openxmlformats.wordprocessingml.document") {
            types.append(docx)
        }
        return types
    }()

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

    private var newPdfPairs: [VocabularyPair] {
        pdfPairs.filter { !existingWordSet.contains($0.english.lowercased()) }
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
            allowedContentTypes: Self.allowedTypes,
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
        if isPDFMode {
            return AnyView(pdfReviewView)
        } else {
            return AnyView(toeicReviewView)
        }
    }

    // PDF mode: hiển thị các cặp từ Anh - Việt lấy trực tiếp từ PDF
    private var pdfReviewView: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading) {
                    Text("\(newPdfPairs.count) từ phát hiện từ PDF")
                        .font(.headline)
                    Text("\(pdfPairs.count - newPdfPairs.count) từ đã có trong flashcard")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(selectedPdfWords.isEmpty ? "Chọn tất cả" : "Bỏ chọn") {
                    if selectedPdfWords.isEmpty {
                        selectedPdfWords = Set(newPdfPairs.map { $0.english })
                    } else {
                        selectedPdfWords.removeAll()
                    }
                }
                .font(.caption)
            }
            .padding()

            Divider()

            if newPdfPairs.isEmpty {
                ContentUnavailableView {
                    Label("Không tìm thấy từ vựng", systemImage: "doc.text.magnifyingglass")
                } description: {
                    Text("Không nhận dạng được cặp từ Anh-Việt trong PDF. Có thể bố cục không được hỗ trợ.")
                }
                .frame(maxHeight: .infinity)
            } else {
                List {
                    ForEach(newPdfPairs, id: \.english) { pair in
                        pdfWordRow(pair)
                    }
                }
                #if os(macOS)
                .listStyle(.inset(alternatesRowBackgrounds: true))
                #endif
            }

            Divider()

            HStack {
                Text("\(selectedPdfWords.count) từ đã chọn")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Nhập \(selectedPdfWords.count) từ vào Flashcard") {
                    importPdfWords()
                }
                .buttonStyle(.borderedProminent)
                .disabled(selectedPdfWords.isEmpty)
            }
            .padding()
        }
    }

    private func pdfWordRow(_ pair: VocabularyPair) -> some View {
        Button {
            if selectedPdfWords.contains(pair.english) {
                selectedPdfWords.remove(pair.english)
            } else {
                selectedPdfWords.insert(pair.english)
            }
        } label: {
        HStack(spacing: 12) {
            Image(systemName: selectedPdfWords.contains(pair.english) ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(selectedPdfWords.contains(pair.english) ? .blue : .secondary)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(pair.english)
                        .font(.body.bold())
                    if !pair.phonetic.isEmpty {
                        Text(pair.phonetic)
                            .font(.caption)
                            .foregroundStyle(.purple)
                    }
                }
                Text(pair.vietnamese)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                SpeechService.shared.speak(pair.english)
            } label: {
                Image(systemName: "speaker.wave.2")
                    .font(.caption)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.blue)
        }
        .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selectedPdfWords.contains(pair.english) ? .isSelected : [])
    }

    // TOEIC mode: match với danh sách TOEIC có sẵn (dành cho TXT/DOCX)
    private var toeicReviewView: some View {
        VStack(spacing: 0) {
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
                                toeicWordRow(word)
                            }
                        }
                    }
                }
                #if os(macOS)
                .listStyle(.inset(alternatesRowBackgrounds: true))
                #endif
            }

            Divider()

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

    private func toeicWordRow(_ word: ToeicWord) -> some View {
        Button {
            if selectedWords.contains(word.english) {
                selectedWords.remove(word.english)
            } else {
                selectedWords.insert(word.english)
            }
        } label: {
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
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selectedWords.contains(word.english) ? .isSelected : [])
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

            Text("Đã thêm \(isPDFMode ? selectedPdfWords.count : selectedWords.count) từ vựng vào bộ flashcard.")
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

        let accessing = url.startAccessingSecurityScopedResource()
        let fileExtension = url.pathExtension.lowercased()

        Task {
            defer {
                if accessing {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                if fileExtension == "pdf" {
                    // PDF: extract lines by bounding box → parse vocab pairs
                    let lines = try DocumentExtractor.extractLines(from: url)
                    let pairs = VocabularyDetector.extractVocabularyPairs(from: lines)

                    await MainActor.run {
                        isPDFMode = true
                        pdfPairs = pairs
                        selectedPdfWords = Set(pairs
                            .filter { !existingWordSet.contains($0.english.lowercased()) }
                            .map { $0.english })
                        step = .reviewWords
                    }
                } else {
                    // TXT/DOCX: extract full text → match against TOEIC list
                    let text = try await DocumentExtractor.extractText(from: url)

                    guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                        await MainActor.run {
                            errorMessage = "Không trích xuất được văn bản từ tài liệu."
                            step = .selectFile
                        }
                        return
                    }

                    let matches = VocabularyDetector.matchToeicWords(from: text)

                    await MainActor.run {
                        isPDFMode = false
                        extractedText = text
                        detectedWords = matches
                        let newWords = matches.filter { !existingWordSet.contains($0.english.lowercased()) }
                        selectedWords = Set(newWords.map { $0.english })
                        step = .reviewWords
                    }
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
        guard !wordsToImport.isEmpty else { step = .done; return }

        let set = makeImportedSet(cardCount: wordsToImport.count)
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
            card.studySet = set
        }
        try? modelContext.save()

        step = .done
    }

    private func importPdfWords() {
        let wordsToImport = newPdfPairs.filter { selectedPdfWords.contains($0.english) }
        guard !wordsToImport.isEmpty else { step = .done; return }

        let set = makeImportedSet(cardCount: wordsToImport.count)
        for pair in wordsToImport {
            let card = FlashCard(
                english: pair.english,
                vietnamese: pair.vietnamese,
                phonetic: pair.phonetic,
                isFromBuiltIn: false
            )
            modelContext.insert(card)
            card.studySet = set
        }
        try? modelContext.save()

        step = .done
    }

    /// Bộ chứa từ vừa import, đặt theo tên file. Phải gắn thẻ vào bộ ngay tại đây: thẻ không
    /// thuộc bộ nào sẽ bị `migrateOrphanCards()` ở StudySetListView quét vào bộ gắn nhãn
    /// "bộ cũ" — từ vừa import mà lại hiện là bộ cũ.
    private func makeImportedSet(cardCount: Int) -> StudySet {
        let base = (fileName as NSString?)?.deletingPathExtension ?? "Tài liệu"
        let set = StudySet(
            name: StudySetCatalog.nameWithDate(base),
            detail: "\(cardCount) từ • import từ tài liệu",
            iconName: "doc.text",
            ownerUserID: userID
        )
        modelContext.insert(set)
        return set
    }
}
