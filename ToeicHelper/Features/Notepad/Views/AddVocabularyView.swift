import SwiftUI
import SwiftData

struct NotepadView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.deps) private var deps

    @State private var viewModel = NotepadViewModel()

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
                    TextField("Nhập từ tiếng Anh...", text: $viewModel.english)
                        .onSubmit { Task { await viewModel.lookup() } }
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled()

                    Button {
                        deps.speech.speak(viewModel.english)
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                    }
                    .disabled(viewModel.english.isEmpty)

                    Button {
                        Task { await viewModel.lookup() }
                    } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    .disabled(viewModel.english.isEmpty || viewModel.isLoading)
                }
            }

            if viewModel.isLoading || !viewModel.phonetic.isEmpty || !viewModel.apiTranslation.isEmpty || viewModel.errorMessage != nil || viewModel.duplicateMessage != nil {
                Section {
                    if viewModel.isLoading {
                        HStack {
                            ProgressView()
                                .controlSize(.small)
                            Text("Đang tra cứu...")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if !viewModel.phonetic.isEmpty {
                        LabeledContent("Phiên âm") {
                            Text(viewModel.phonetic)
                                .font(.system(.body, design: .serif))
                                .foregroundStyle(.purple)
                        }
                    }

                    if !viewModel.apiTranslation.isEmpty {
                        LabeledContent("Dịch máy") {
                            Text(viewModel.apiTranslation)
                                .foregroundStyle(.blue)
                        }
                    }

                    if let errorMessage = viewModel.errorMessage {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                            .font(.caption)
                    }

                    if let duplicateMessage = viewModel.duplicateMessage {
                        Text(duplicateMessage)
                            .foregroundStyle(.red)
                            .font(.caption)
                    }
                }
            }

            Section("Nghĩa tiếng Việt") {
                TextField("Nhập nghĩa tiếng Việt...", text: $viewModel.vietnamese)
            }

            Section {
                saveButton
                saveWithFlashcardButton
                Button("Xoá", role: .destructive) {
                    withAnimation { viewModel.clearAll() }
                }

                if let savedMessage = viewModel.savedMessage {
                    Text(savedMessage)
                        .font(.caption)
                        .foregroundStyle(.green)
                        .transition(.opacity)
                }
            }
        }
        .formStyle(.grouped)
        .animation(.default, value: viewModel.savedMessage)
        .animation(.default, value: viewModel.duplicateMessage)
        .onAppear {
            viewModel.configure(
                translator: deps.translator,
                vocabRepository: deps.makeVocabularyRepository(modelContext),
                flashCardRepository: deps.makeFlashCardRepository(modelContext)
            )
        }
    }

    private var saveButton: some View {
        Button("Lưu từ này") {
            viewModel.save()
        }
        .buttonStyle(.borderedProminent)
        .disabled(!viewModel.canSave)
        #if os(macOS)
        .keyboardShortcut("s", modifiers: .command)
        #endif
    }

    private var saveWithFlashcardButton: some View {
        Button("Lưu + Flashcard") {
            viewModel.saveWithFlashcard()
        }
        .buttonStyle(.bordered)
        .disabled(!viewModel.canSave)
    }
}
