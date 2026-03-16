import SwiftUI
import SwiftData

struct FlashCardDeckView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FlashCard.nextReviewDate) private var allCards: [FlashCard]

    @State private var selectedCategory: String = "Tất cả"
    @State private var showingImport = false
    @State private var showingDocumentImport = false
    @State private var importedCount = 0
    @State private var showImportSuccess = false
    @State private var studyMode: StudyMode = .dueCards

    enum StudyMode: String, CaseIterable {
        case dueCards = "Cần ôn"
        case allCards = "Tất cả"
        case newCards = "Từ mới"
        case hardCards = "Từ khó"
    }

    private var categories: [String] {
        var cats = Set(allCards.map { $0.category }).sorted()
        cats.insert("Tất cả", at: 0)
        return cats
    }

    private var studyCards: [FlashCard] {
        var cards = allCards

        // Filter by category
        if selectedCategory != "Tất cả" {
            cards = cards.filter { $0.category == selectedCategory }
        }

        // Filter by study mode
        switch studyMode {
        case .dueCards:
            cards = cards.filter { $0.isDueForReview }
        case .allCards:
            break
        case .newCards:
            cards = cards.filter { $0.level == 0 }
        case .hardCards:
            cards = cards.filter { $0.level <= 1 && $0.wrongCount > 0 }
        }

        return cards.shuffled()
    }

    private var dueCount: Int { allCards.filter { $0.isDueForReview }.count }
    private var masteredCount: Int { allCards.filter { $0.level >= 4 }.count }

    var body: some View {
        VStack(spacing: 0) {
            // Segmented control + category filter below toolbar
            filterBar

            if allCards.isEmpty {
                emptyStateView
            } else if studyCards.isEmpty {
                noCardsToStudyView
            } else {
                studySessionView
            }
        }
        .background(.background)
        #if os(macOS)
        .navigationTitle("Flash Cards")
        #endif
        .toolbar {
            ToolbarItem(placement: .automatic) {
                HStack(spacing: 12) {
                    Label("\(dueCount)", systemImage: "clock.badge.exclamationmark")
                        .foregroundStyle(.orange)
                    Label("\(masteredCount)", systemImage: "checkmark.seal.fill")
                        .foregroundStyle(.green)
                    Text("\(allCards.count) từ")
                        .foregroundStyle(.secondary)
                }
                .font(.caption)
            }

            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Section("Nhập từ vựng") {
                        Button {
                            showingImport = true
                        } label: {
                            Label("Bộ từ TOEIC có sẵn", systemImage: "text.book.closed")
                        }
                        Button {
                            showingDocumentImport = true
                        } label: {
                            Label("Từ tài liệu (PDF/Word/TXT)", systemImage: "doc.text.magnifyingglass")
                        }
                    }
                } label: {
                    Label("Thêm", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showingImport) {
            importView
        }
        .sheet(isPresented: $showingDocumentImport) {
            DocumentImportView()
        }
        .alert("Đã nhập từ vựng!", isPresented: $showImportSuccess) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Đã thêm \(importedCount) từ vựng TOEIC vào bộ flashcard.")
        }
    }

    // MARK: - Filter Bar
    private var filterBar: some View {
        VStack(spacing: 0) {
            // Study mode segmented control
            Picker("Chế độ", selection: $studyMode) {
                ForEach(StudyMode.allCases, id: \.self) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, 8)

            // Category filter (only when cards exist)
            if !allCards.isEmpty {
                Divider()
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(categories, id: \.self) { category in
                            categoryChip(category)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 6)
                }

            }

            Divider()
        }
    }

    private func categoryChip(_ category: String) -> some View {
        let isSelected = selectedCategory == category
        return Button {
            selectedCategory = category
        } label: {
            Text(category)
                .font(.caption)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isSelected ? Color.accentColor : Color.secondary.opacity(0.12), in: Capsule())
                .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Empty State
    private var emptyStateView: some View {
        ContentUnavailableView {
            Label("Chưa có flashcard", systemImage: "rectangle.on.rectangle.angled")
        } description: {
            Text("Nhập bộ từ vựng TOEIC hoặc từ tài liệu để bắt đầu học")
        } actions: {
            VStack(spacing: 10) {
                Button("Nhập từ vựng TOEIC") {
                    showingImport = true
                }
                .buttonStyle(.borderedProminent)

                Button("Nhập từ tài liệu (PDF/Word)") {
                    showingDocumentImport = true
                }
                .buttonStyle(.bordered)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var noCardsToStudyView: some View {
        ContentUnavailableView {
            Label("Hoàn thành!", systemImage: "checkmark.seal.fill")
        } description: {
            Text(studyMode == .dueCards
                 ? "Bạn đã ôn hết các từ cần ôn. Quay lại sau nhé!"
                 : "Không có từ nào phù hợp với bộ lọc này.")
        } actions: {
            if studyMode == .dueCards {
                Button("Ôn lại tất cả") {
                    studyMode = .allCards
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .frame(maxHeight: .infinity)
    }

    // MARK: - Study Session
    @State private var currentIndex = 0
    @State private var sessionCorrect = 0
    @State private var sessionWrong = 0
    @State private var sessionComplete = false
    @State private var cardID = UUID()

    private var studySessionView: some View {
        VStack(spacing: 0) {
            // Progress bar
            GeometryReader { geo in
                let total = studyCards.count
                let progress = total > 0 ? CGFloat(currentIndex) / CGFloat(total) : 0
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.secondary.opacity(0.15))
                    Rectangle()
                        .fill(Color.accentColor)
                        .frame(width: geo.size.width * progress)
                }
            }
            .frame(height: 4)

            // Session stats
            HStack {
                Text("\(currentIndex + 1)/\(studyCards.count)")
                    .font(.caption.bold())
                Spacer()
                HStack(spacing: 12) {
                    Label("\(sessionCorrect)", systemImage: "checkmark.circle")
                        .foregroundStyle(.green)
                        .font(.caption)
                    Label("\(sessionWrong)", systemImage: "xmark.circle")
                        .foregroundStyle(.red)
                        .font(.caption)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 6)

            if sessionComplete {
                sessionCompleteView
            } else if currentIndex < studyCards.count {
                FlashCardView(
                    card: studyCards[currentIndex],
                    onCorrect: {
                        markCorrect()
                    },
                    onWrong: {
                        markWrong()
                    }
                )
                .id(cardID)
                .padding()
                .frame(maxHeight: .infinity)
            }
        }
    }

    private var sessionCompleteView: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "party.popper.fill")
                .font(.system(size: 60))
                .foregroundStyle(.orange)

            Text("Hoàn thành phiên học!")
                .font(.title2.bold())

            HStack(spacing: 30) {
                VStack {
                    Text("\(sessionCorrect)")
                        .font(.title.bold())
                        .foregroundStyle(.green)
                    Text("Đúng")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                VStack {
                    Text("\(sessionWrong)")
                        .font(.title.bold())
                        .foregroundStyle(.red)
                    Text("Sai")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                VStack {
                    let total = sessionCorrect + sessionWrong
                    Text(total > 0 ? "\(Int(Double(sessionCorrect) / Double(total) * 100))%" : "0%")
                        .font(.title.bold())
                        .foregroundStyle(.blue)
                    Text("Chính xác")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Button("Học tiếp") {
                resetSession()
            }
            .buttonStyle(.borderedProminent)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Actions
    private func markCorrect() {
        guard currentIndex < studyCards.count else { return }
        studyCards[currentIndex].markCorrect()
        sessionCorrect += 1
        nextCard()
    }

    private func markWrong() {
        guard currentIndex < studyCards.count else { return }
        studyCards[currentIndex].markWrong()
        sessionWrong += 1
        nextCard()
    }

    private func nextCard() {
        if currentIndex + 1 >= studyCards.count {
            sessionComplete = true
        } else {
            currentIndex += 1
            cardID = UUID()
        }
    }

    private func resetSession() {
        currentIndex = 0
        sessionCorrect = 0
        sessionWrong = 0
        sessionComplete = false
        cardID = UUID()
    }

    // MARK: - Import View
    private var importView: some View {
        NavigationStack {
            ImportToeicView(modelContext: modelContext, existingWords: Set(allCards.map { $0.english.lowercased() })) { count in
                importedCount = count
                showingImport = false
                if count > 0 {
                    showImportSuccess = true
                    resetSession()
                }
            }
        }
    }
}

// MARK: - Import TOEIC View
struct ImportToeicView: View {
    let modelContext: ModelContext
    let existingWords: Set<String>
    let onDone: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var selectedCategories: Set<String> = []
    @State private var selectAll = false

    private var availableCategories: [(String, Int)] {
        let grouped = Dictionary(grouping: ToeicVocabularyData.allWords) { $0.category }
        return grouped.map { (key, value) in
            let newCount = value.filter { !existingWords.contains($0.english.lowercased()) }.count
            return (key, newCount)
        }
        .sorted { $0.0 < $1.0 }
    }

    private var totalNewWords: Int {
        if selectedCategories.isEmpty { return 0 }
        return ToeicVocabularyData.allWords
            .filter { selectedCategories.contains($0.category) }
            .filter { !existingWords.contains($0.english.lowercased()) }
            .count
    }

    var body: some View {
        List {
            Section {
                Toggle("Chọn tất cả", isOn: $selectAll)
                    .onChange(of: selectAll) { _, newValue in
                        if newValue {
                            selectedCategories = Set(availableCategories.map { $0.0 })
                        } else {
                            selectedCategories.removeAll()
                        }
                    }
            }

            Section("Chọn chủ đề để nhập") {
                ForEach(availableCategories, id: \.0) { category, newCount in
                    HStack {
                        Image(systemName: selectedCategories.contains(category) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(selectedCategories.contains(category) ? .blue : .secondary)

                        Text(category)

                        Spacer()

                        Text("\(newCount) từ mới")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if selectedCategories.contains(category) {
                            selectedCategories.remove(category)
                        } else {
                            selectedCategories.insert(category)
                        }
                    }
                }
            }

            Section {
                HStack {
                    Text("Tổng từ mới sẽ nhập:")
                    Spacer()
                    Text("\(totalNewWords)")
                        .bold()
                        .foregroundStyle(.blue)
                }
            }
        }
        .navigationTitle("Nhập từ vựng TOEIC")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Hủy") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Nhập \(totalNewWords) từ") {
                    importWords()
                }
                .disabled(totalNewWords == 0)
                .bold()
            }
        }
    }

    private func importWords() {
        let wordsToImport = ToeicVocabularyData.allWords
            .filter { selectedCategories.contains($0.category) }
            .filter { !existingWords.contains($0.english.lowercased()) }

        for word in wordsToImport {
            let card = FlashCard(
                english: word.english,
                vietnamese: word.vietnamese,
                phonetic: word.phonetic,
                category: word.category,
                example: word.example,
                isFromBuiltIn: true
            )
            modelContext.insert(card)
        }

        onDone(wordsToImport.count)
    }
}
