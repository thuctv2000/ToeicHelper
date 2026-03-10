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

    private func lookup() {
        isLoading = true
        errorMessage = nil
        savedMessage = nil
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

    private func clearAll() {
        english = ""
        vietnamese = ""
        phonetic = ""
        apiTranslation = ""
        errorMessage = nil
        savedMessage = nil
    }
}
