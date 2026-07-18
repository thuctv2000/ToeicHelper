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
        Form {
            #if os(macOS)
            Section {
                Label("Notepad", systemImage: "note.text")
                    .font(.headline)
            }
            #endif

            Section("Từ tiếng Anh") {
                HStack(spacing: 8) {
                    TextField("Nhập từ tiếng Anh...", text: $english)
                        .onSubmit { lookup() }
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled()

                    Button {
                        SpeechService.shared.speak(english)
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                    }
                    .disabled(english.isEmpty)

                    Button {
                        lookup()
                    } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    .disabled(english.isEmpty || isLoading)
                }
            }

            if isLoading || !phonetic.isEmpty || !apiTranslation.isEmpty || errorMessage != nil || duplicateMessage != nil {
                Section {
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
                        LabeledContent("Phiên âm") {
                            Text(phonetic)
                                .font(.system(.body, design: .serif))
                                .foregroundStyle(.purple)
                        }
                    }

                    if !apiTranslation.isEmpty {
                        LabeledContent("Dịch máy") {
                            Text(apiTranslation)
                                .foregroundStyle(.blue)
                        }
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
                }
            }

            Section("Nghĩa tiếng Việt") {
                TextField("Nhập nghĩa tiếng Việt...", text: $vietnamese)
            }

            Section {
                saveButton
                saveWithFlashcardButton
                Button("Xoá", role: .destructive) {
                    clearAll()
                }

                if let savedMessage {
                    Text(savedMessage)
                        .font(.caption)
                        .foregroundStyle(.green)
                        .transition(.opacity)
                }
            }
        }
        .formStyle(.grouped)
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
