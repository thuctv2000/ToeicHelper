import SwiftUI
import SwiftData

struct NotepadView: View {
    @Environment(\.modelContext) private var modelContext

    @State private var english = ""
    @State private var vietnamese = ""
    @State private var phonetic = ""
    @State private var apiTranslation = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var savedMessage: String?
    @State private var duplicateMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            #if os(macOS)
            HStack {
                Image(systemName: "note.text")
                Text("Notepad")
                    .font(.headline)
            }
            .padding(.horizontal)
            .padding(.top, 12)
            .padding(.bottom, 8)

            Divider()
            #endif

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // English input
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Từ tiếng Anh")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        HStack(spacing: 8) {
                            TextField("Nhập từ tiếng Anh...", text: $english)
                                .textFieldStyle(.roundedBorder)
                                .onSubmit { lookup() }
                                #if os(iOS)
                                .autocapitalization(.none)
                                .autocorrectionDisabled()
                                #endif

                            Button {
                                SpeechService.shared.speak(english)
                            } label: {
                                Image(systemName: "speaker.wave.2.fill")
                                    .frame(width: 28, height: 28)
                            }
                            .disabled(english.isEmpty)

                            Button {
                                lookup()
                            } label: {
                                Image(systemName: "magnifyingglass")
                                    .frame(width: 28, height: 28)
                            }
                            .disabled(english.isEmpty || isLoading)
                        }
                    }

                    // Result section
                    if isLoading {
                        HStack {
                            ProgressView()
                                .controlSize(.small)
                            Text("Đang tra cứu...")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if !phonetic.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "waveform")
                                .foregroundStyle(.purple)
                                .font(.caption)
                            Text(phonetic)
                                .font(.system(.body, design: .serif))
                                .foregroundStyle(.purple)
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.purple.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                    }

                    if !apiTranslation.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Dịch máy")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(apiTranslation)
                                .foregroundStyle(.blue)
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                            .font(.caption)
                    }

                    if let duplicateMessage {
                        Text(duplicateMessage)
                            .foregroundStyle(.red)
                            .font(.caption)
                    }

                    Divider()

                    // Vietnamese input
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Nghĩa tiếng Việt")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        TextField("Nhập nghĩa tiếng Việt...", text: $vietnamese)
                            .textFieldStyle(.roundedBorder)
                    }

                    // Save button
                    HStack {
                        saveButton

                        saveWithFlashcardButton

                        Button("Xoá") {
                            clearAll()
                        }
                        .foregroundStyle(.secondary)

                        if let savedMessage {
                            Text(savedMessage)
                                .font(.caption)
                                .foregroundStyle(.green)
                                .transition(.opacity)
                        }
                    }
                }
                .padding()
                .readableWidth()
            }
        }
        .background(.background)
    }

    private var saveButton: some View {
        Button("Lưu từ này") {
            save()
        }
        .buttonStyle(.borderedProminent)
        .disabled(english.isEmpty || vietnamese.isEmpty)
        #if os(macOS)
        .keyboardShortcut("s", modifiers: .command)
        #endif
    }

    private var saveWithFlashcardButton: some View {
        Button("Lưu + Flashcard") {
            saveWithFlashcard()
        }
        .buttonStyle(.bordered)
        .disabled(english.isEmpty || vietnamese.isEmpty)
    }

    private func lookup() {
        isLoading = true
        errorMessage = nil
        savedMessage = nil
        duplicateMessage = nil
        let word = english.trimmingCharacters(in: .whitespaces)

        Task {
            async let translationResult = TranslationService.shared.translate(word: word)
            async let phoneticResult = TranslationService.shared.fetchPhonetic(word: word)

            do {
                let translation = try await translationResult
                apiTranslation = translation
                if vietnamese.isEmpty {
                    vietnamese = translation
                }
            } catch {
                errorMessage = "Lỗi dịch: \(error.localizedDescription)"
            }

            do {
                let ph = try await phoneticResult
                phonetic = ph
            } catch {
                // Phonetic not found is not critical
            }

            isLoading = false
        }
    }

    private func save() {
        guard !isDuplicate() else { return }
        let vocab = Vocabulary(
            english: english.trimmingCharacters(in: .whitespaces),
            vietnamese: vietnamese.trimmingCharacters(in: .whitespaces),
            phonetic: phonetic,
            apiTranslation: apiTranslation
        )
        modelContext.insert(vocab)
        withAnimation {
            savedMessage = "Đã lưu '\(english)'"
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            clearAll()
        }
    }

    private func saveWithFlashcard() {
        guard !isDuplicate() else { return }
        let trimmedEnglish = english.trimmingCharacters(in: .whitespaces)
        let trimmedVietnamese = vietnamese.trimmingCharacters(in: .whitespaces)

        let vocab = Vocabulary(
            english: trimmedEnglish,
            vietnamese: trimmedVietnamese,
            phonetic: phonetic,
            apiTranslation: apiTranslation
        )
        modelContext.insert(vocab)

        let set = NotepadFlashcardHelper.findOrCreateStudySet(modelContext: modelContext)
        let word = trimmedEnglish.lowercased()
        if !set.cards.contains(where: { $0.english.lowercased() == word }) {
            let card = FlashCard(english: trimmedEnglish, vietnamese: trimmedVietnamese, phonetic: phonetic)
            modelContext.insert(card)
            card.studySet = set
        }
        try? modelContext.save()

        withAnimation {
            savedMessage = "Đã lưu '\(english)' + Flashcard"
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            clearAll()
        }
    }

    /// Kiểm tra trùng theo english (không phân biệt hoa/thường, đã trim). Nếu trùng thì hiển thị
    /// thông báo và chặn lưu.
    private func isDuplicate() -> Bool {
        let word = english.trimmingCharacters(in: .whitespaces).lowercased()
        let descriptor = FetchDescriptor<Vocabulary>()
        let existing = (try? modelContext.fetch(descriptor)) ?? []
        guard existing.contains(where: { $0.english.trimmingCharacters(in: .whitespaces).lowercased() == word }) else {
            duplicateMessage = nil
            return false
        }
        withAnimation {
            duplicateMessage = "Đã có từ này"
        }
        return true
    }

    private func clearAll() {
        english = ""
        vietnamese = ""
        phonetic = ""
        apiTranslation = ""
        errorMessage = nil
        savedMessage = nil
        duplicateMessage = nil
    }
}

// MARK: - Notepad -> Flashcard helper

/// Tìm-hoặc-tạo bộ Flash Cards cho từ lưu từ Notepad — cùng mẫu với VocabFlashcardHelper
/// (ListeningLessonDetailView.swift) nhưng viết riêng vì file đó thuộc phần khác.
enum NotepadFlashcardHelper {
    static let studySetName = "Từ Notepad"

    static func findOrCreateStudySet(modelContext: ModelContext) -> StudySet {
        let name = studySetName
        let descriptor = FetchDescriptor<StudySet>(predicate: #Predicate { $0.name == name })
        if let existing = try? modelContext.fetch(descriptor).first {
            return existing
        }
        let set = StudySet(
            name: studySetName,
            detail: "Từ vựng lưu từ Notepad",
            iconName: "note.text",
            ownerUserID: AuthService.shared.userID ?? ""
        )
        modelContext.insert(set)
        return set
    }
}
