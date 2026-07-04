import SwiftUI
import SwiftData

struct StudySetDetailView: View {
    @Bindable var studySet: StudySet
    @Environment(\.modelContext) private var modelContext

    @State private var filter: StateFilter = .all
    @State private var hideMastered = false
    @State private var showingSession = false
    @State private var showingIntervalSettings = false
    @State private var isRenaming = false
    @State private var renameText = ""

    enum StateFilter: String, CaseIterable {
        case all = "Tất cả"
        case notStarted = "Chưa học"
        case due = "Cần ôn"
        case waiting = "Đang chờ"
        case mastered = "Đã thuộc"
    }

    private var filteredCards: [FlashCard] {
        let cards = studySet.cards.sorted { $0.english < $1.english }
        let stateFiltered: [FlashCard]
        switch filter {
        case .all: stateFiltered = cards
        case .notStarted: stateFiltered = cards.filter { $0.learningState == .notStarted }
        case .due: stateFiltered = cards.filter { $0.learningState == .due }
        case .waiting: stateFiltered = cards.filter { $0.learningState == .waiting }
        case .mastered: stateFiltered = cards.filter { $0.learningState == .mastered }
        }
        guard hideMastered else { return stateFiltered }
        return stateFiltered.filter { $0.learningState != .mastered }
    }

    var body: some View {
        VStack(spacing: 0) {
            summaryGrid
                .padding()

            Button {
                showingSession = true
            } label: {
                Label("Bắt đầu học", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal)
            .disabled(studySet.newCount == 0 && studySet.dueCount == 0)

            Picker("Lọc", selection: $filter) {
                ForEach(StateFilter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical)

            List {
                Section {
                    Toggle("Ẩn từ đã thuộc", isOn: $hideMastered)
                }

                if filteredCards.isEmpty {
                    Section {
                        Text("Không có từ")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                    }
                } else {
                    Section {
                        ForEach(filteredCards) { card in
                            cardRow(card)
                        }
                    }
                }
            }
            #if os(macOS)
            .listStyle(.inset(alternatesRowBackgrounds: true))
            #endif
        }
        .navigationTitle(studySet.name)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .navigationDestination(isPresented: $showingSession) {
            StudySessionView(studySet: studySet)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingIntervalSettings = true
                } label: {
                    Label("Cài đặt ôn tập", systemImage: "slider.horizontal.3")
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    renameText = studySet.name
                    isRenaming = true
                } label: {
                    Label("Đổi tên", systemImage: "pencil")
                }
            }
        }
        .sheet(isPresented: $showingIntervalSettings) {
            NavigationStack { StudySetIntervalSettingsView(studySet: studySet) }
        }
        .alert("Đổi tên bộ", isPresented: $isRenaming) {
            TextField("Tên bộ", text: $renameText)
            Button("Hủy", role: .cancel) {}
            Button("Lưu") {
                let trimmed = renameText.trimmingCharacters(in: .whitespaces)
                guard !trimmed.isEmpty else { return }
                studySet.name = trimmed
                try? modelContext.save()
            }
        }
    }

    // MARK: - Summary
    private var summaryGrid: some View {
        let columns = [GridItem(.flexible()), GridItem(.flexible())]
        return LazyVGrid(columns: columns, spacing: 12) {
            summaryCard("Chưa học", studySet.newCount, "circle.dashed", .gray)
            summaryCard("Cần ôn", studySet.dueCount, "clock.badge.exclamationmark", .orange)
            summaryCard("Đang chờ", studySet.waitingCount, "hourglass", .blue)
            summaryCard("Đã thuộc", studySet.masteredCount, "checkmark.seal.fill", .green)
        }
    }

    private func summaryCard(_ title: String, _ count: Int, _ icon: String, _ color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(count)").font(.title3.bold())
                Text(title).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(12)
        .background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
    }

    private func cardRow(_ card: FlashCard) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(card.english).font(.body.weight(.medium))
                Text(card.vietnamese).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(card.learningState.label)
                .font(.caption2)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(stateColor(card.learningState).opacity(0.18), in: Capsule())
                .foregroundStyle(stateColor(card.learningState))
            if card.isMastered {
                Button {
                    card.unmarkMastered()
                } label: {
                    Image(systemName: "arrow.uturn.backward.circle")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Đưa trở lại vòng ôn")
            }
        }
    }

    private func stateColor(_ state: LearningState) -> Color {
        switch state {
        case .notStarted: return .gray
        case .due: return .orange
        case .waiting: return .blue
        case .mastered: return .green
        }
    }
}
