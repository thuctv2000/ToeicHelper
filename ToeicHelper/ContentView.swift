import SwiftUI
import SwiftData

enum DateFilter: String, CaseIterable {
    case all = "Tất cả"
    case today = "Hôm nay"
    case yesterday = "Hôm qua"
    case thisWeek = "Tuần này"
    case thisMonth = "Tháng này"
    case custom = "Tuỳ chọn"
}

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Vocabulary.createdAt, order: .reverse) private var allVocabularies: [Vocabulary]

    @State private var searchText = ""
    @State private var dateFilter: DateFilter = .all
    @State private var customStartDate = Calendar.current.date(byAdding: .day, value: -7, to: .now)!
    @State private var customEndDate = Date.now

    private var filteredVocabularies: [Vocabulary] {
        var result = allVocabularies

        let calendar = Calendar.current
        let now = Date.now

        switch dateFilter {
        case .all:
            break
        case .today:
            let startOfDay = calendar.startOfDay(for: now)
            result = result.filter { $0.createdAt >= startOfDay }
        case .yesterday:
            let startOfYesterday = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -1, to: now)!)
            let startOfToday = calendar.startOfDay(for: now)
            result = result.filter { $0.createdAt >= startOfYesterday && $0.createdAt < startOfToday }
        case .thisWeek:
            let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
            result = result.filter { $0.createdAt >= startOfWeek }
        case .thisMonth:
            let startOfMonth = calendar.dateInterval(of: .month, for: now)?.start ?? now
            result = result.filter { $0.createdAt >= startOfMonth }
        case .custom:
            let start = calendar.startOfDay(for: customStartDate)
            let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: customEndDate))!
            result = result.filter { $0.createdAt >= start && $0.createdAt < end }
        }

        if !searchText.isEmpty {
            result = result.filter {
                $0.english.localizedCaseInsensitiveContains(searchText) ||
                $0.vietnamese.localizedCaseInsensitiveContains(searchText)
            }
        }

        return result
    }

    var body: some View {
        #if os(macOS)
        macOSLayout
        #else
        iOSLayout
        #endif
    }

    // MARK: - macOS Layout (2 panels)
    #if os(macOS)
    private var macOSLayout: some View {
        HSplitView {
            NotepadView()
                .frame(minWidth: 280, idealWidth: 320)

            vocabularyListView
                .frame(minWidth: 400)
        }
        .frame(minWidth: 750, minHeight: 450)
    }
    #endif

    // MARK: - iOS Layout (Tab based)
    #if os(iOS)
    private var iOSLayout: some View {
        TabView {
            NavigationStack {
                NotepadView()
                    .navigationTitle("Notepad")
                    .navigationBarTitleDisplayMode(.inline)
            }
            .tabItem {
                Label("Notepad", systemImage: "note.text")
            }

            NavigationStack {
                vocabularyListView
                    .navigationTitle("Từ vựng")
                    .navigationBarTitleDisplayMode(.inline)
            }
            .tabItem {
                Label("Từ vựng", systemImage: "book.fill")
            }
        }
    }
    #endif

    // MARK: - Shared vocabulary list
    private var vocabularyListView: some View {
        VStack(spacing: 0) {
            filterBar
            Divider()

            if filteredVocabularies.isEmpty {
                ContentUnavailableView {
                    Label("Chưa có từ vựng", systemImage: "book.closed")
                } description: {
                    Text(searchText.isEmpty
                         ? "Nhập từ ở Notepad và bấm Lưu"
                         : "Không tìm thấy từ phù hợp")
                }
                .frame(maxHeight: .infinity)
            } else {
                List {
                    ForEach(filteredVocabularies) { vocab in
                        VocabularyRowView(vocab: vocab)
                    }
                    .onDelete(perform: deleteVocabularies)
                }
                #if os(macOS)
                .listStyle(.inset(alternatesRowBackgrounds: true))
                #endif
            }
        }
    }

    private var filterBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Tìm kiếm...", text: $searchText)
                    #if os(macOS)
                    .textFieldStyle(.plain)
                    #else
                    .textFieldStyle(.roundedBorder)
                    #endif

                Picker("", selection: $dateFilter) {
                    ForEach(DateFilter.allCases, id: \.self) { filter in
                        Text(filter.rawValue).tag(filter)
                    }
                }
                .pickerStyle(.menu)
                #if os(macOS)
                .frame(width: 130)
                #endif

                Text("\(filteredVocabularies.count) từ")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if dateFilter == .custom {
                HStack {
                    Text("Từ")
                        .font(.caption)
                    DatePicker("", selection: $customStartDate, displayedComponents: .date)
                        .labelsHidden()
                    Text("→")
                    DatePicker("", selection: $customEndDate, displayedComponents: .date)
                        .labelsHidden()
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        #if os(macOS)
        .background(.bar)
        #endif
    }

    private func deleteVocabularies(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(filteredVocabularies[index])
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: Vocabulary.self, inMemory: true)
}
