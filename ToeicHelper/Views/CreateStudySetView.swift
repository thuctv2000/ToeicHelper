import SwiftUI
import SwiftData

/// Tạo bộ từ vựng tùy chỉnh: đặt tên rồi chọn nguồn từ
/// (từ vựng đã lưu trong app, hoặc các chủ đề TOEIC dựng sẵn).
struct CreateStudySetView: View {
    /// Context của view cha (xem ghi chú ở AddBuiltInSetView).
    let modelContext: ModelContext
    let userID: String
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Vocabulary.createdAt, order: .reverse) private var savedVocab: [Vocabulary]

    @State private var name = ""
    @State private var source: Source = .saved
    @State private var selectedVocab: Set<PersistentIdentifier> = []
    @State private var selectedCategories: Set<String> = []

    enum Source: String, CaseIterable {
        case saved = "Từ vựng đã lưu"
        case toeic = "Chủ đề TOEIC"
    }

    private var selectedCount: Int {
        switch source {
        case .saved: return selectedVocab.count
        case .toeic:
            return ToeicVocabularyData.allWords
                .filter { selectedCategories.contains($0.category) }.count
        }
    }

    private var canCreate: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && selectedCount > 0
    }

    var body: some View {
        Form {
            Section("Tên bộ") {
                TextField("Vd: Từ ôn cấp tốc", text: $name)
            }

            Section {
                Picker("Nguồn từ", selection: $source) {
                    ForEach(Source.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }

            switch source {
            case .saved: savedSection
            case .toeic: toeicSection
            }
        }
        .navigationTitle("Tạo bộ mới")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #else
        .frame(minWidth: 420, minHeight: 520)
        #endif
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Hủy") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Tạo (\(selectedCount))") { createSet() }
                    .disabled(!canCreate)
                    .bold()
            }
        }
    }

    @ViewBuilder
    private var savedSection: some View {
        if savedVocab.isEmpty {
            Section {
                Text("Chưa có từ vựng nào được lưu. Hãy thêm từ ở Notepad.")
                    .foregroundStyle(.secondary)
            }
        } else {
            Section("Chọn từ (\(selectedVocab.count))") {
                ForEach(savedVocab) { vocab in
                    Button {
                        toggle(vocab.persistentModelID, in: &selectedVocab)
                    } label: {
                        HStack {
                            Image(systemName: selectedVocab.contains(vocab.persistentModelID) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(selectedVocab.contains(vocab.persistentModelID) ? .blue : .secondary)
                            VStack(alignment: .leading) {
                                Text(vocab.english)
                                Text(vocab.vietnamese).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var toeicSection: some View {
        Section("Chọn chủ đề") {
            ForEach(StudySetCatalog.categoryTemplates) { template in
                let category = template.words.first?.category ?? template.name
                Button {
                    toggle(category, in: &selectedCategories)
                } label: {
                    HStack {
                        Image(systemName: selectedCategories.contains(category) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(selectedCategories.contains(category) ? .blue : .secondary)
                        Text(template.name)
                        Spacer()
                        Text("\(template.words.count) từ")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func toggle<T: Hashable>(_ value: T, in set: inout Set<T>) {
        if set.contains(value) { set.remove(value) } else { set.insert(value) }
    }

    private func createSet() {
        let set = StudySet(
            name: StudySetCatalog.nameWithDate(name.trimmingCharacters(in: .whitespaces)),
            detail: "\(selectedCount) từ • tự tạo",
            iconName: "star.fill",
            ownerUserID: userID
        )
        modelContext.insert(set)

        switch source {
        case .saved:
            for vocab in savedVocab where selectedVocab.contains(vocab.persistentModelID) {
                let card = FlashCard(
                    english: vocab.english,
                    vietnamese: vocab.vietnamese,
                    phonetic: vocab.phonetic
                )
                modelContext.insert(card)
                card.studySet = set
            }
        case .toeic:
            for word in ToeicVocabularyData.allWords where selectedCategories.contains(word.category) {
                let card = FlashCard(
                    english: word.english,
                    vietnamese: word.vietnamese,
                    phonetic: word.phonetic,
                    category: word.category,
                    example: word.example
                )
                modelContext.insert(card)
                card.studySet = set
            }
        }
        try? modelContext.save()
        dismiss()
    }
}
