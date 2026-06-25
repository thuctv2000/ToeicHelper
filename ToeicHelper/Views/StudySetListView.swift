import SwiftUI
import SwiftData

/// Màn gốc của tab Flash Cards: danh sách các bộ từ vựng.
struct StudySetListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StudySet.createdAt, order: .reverse) private var sets: [StudySet]
    @Query private var orphanCards: [FlashCard]

    @State private var showingBuiltIn = false
    @State private var showingCreate = false

    init() {
        // Thẻ cũ chưa thuộc bộ nào (dữ liệu trước khi có StudySet).
        _orphanCards = Query(filter: #Predicate<FlashCard> { $0.studySet == nil })
    }

    var body: some View {
        Group {
            if sets.isEmpty {
                emptyView
            } else {
                List {
                    ForEach(sets) { set in
                        NavigationLink(value: set) {
                            setRow(set)
                        }
                    }
                    .onDelete(perform: deleteSets)
                }
                #if os(macOS)
                .listStyle(.inset(alternatesRowBackgrounds: true))
                #endif
            }
        }
        .navigationTitle("Bộ từ vựng")
        .navigationDestination(for: StudySet.self) { set in
            StudySetDetailView(studySet: set)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button {
                        showingCreate = true
                    } label: {
                        Label("Tạo bộ mới", systemImage: "square.and.pencil")
                    }
                    Button {
                        showingBuiltIn = true
                    } label: {
                        Label("Thêm bộ dựng sẵn", systemImage: "books.vertical")
                    }
                } label: {
                    Label("Thêm", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showingBuiltIn) {
            NavigationStack { AddBuiltInSetView() }
        }
        .sheet(isPresented: $showingCreate) {
            NavigationStack { CreateStudySetView() }
        }
        .onAppear(perform: migrateOrphanCards)
    }

    private func setRow(_ set: StudySet) -> some View {
        HStack(spacing: 14) {
            Image(systemName: set.iconName)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 3) {
                Text(set.name).font(.headline)
                HStack(spacing: 10) {
                    miniStat("\(set.newCount)", "chưa học", .gray)
                    miniStat("\(set.dueCount)", "cần ôn", .orange)
                    miniStat("\(set.masteredCount)", "đã thuộc", .green)
                }
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }

    private func miniStat(_ value: String, _ label: String, _ color: Color) -> some View {
        HStack(spacing: 3) {
            Text(value).font(.caption.bold()).foregroundStyle(color)
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
    }

    private var emptyView: some View {
        ContentUnavailableView {
            Label("Chưa có bộ từ vựng", systemImage: "rectangle.stack.badge.plus")
        } description: {
            Text("Tạo bộ mới hoặc thêm bộ dựng sẵn để bắt đầu học")
        } actions: {
            VStack(spacing: 10) {
                Button("Thêm bộ dựng sẵn") { showingBuiltIn = true }
                    .buttonStyle(.borderedProminent)
                Button("Tạo bộ mới") { showingCreate = true }
                    .buttonStyle(.bordered)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func deleteSets(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(sets[index])
        }
    }

    /// Gom thẻ cũ (chưa thuộc bộ nào) theo category thành các bộ riêng.
    private func migrateOrphanCards() {
        guard !orphanCards.isEmpty else { return }
        let grouped = Dictionary(grouping: orphanCards) { card in
            card.category.isEmpty ? "Khác" : card.category
        }
        for (category, cards) in grouped {
            let set = StudySet(
                name: StudySetCatalog.vietnameseName(for: category),
                detail: "\(cards.count) từ • bộ cũ",
                iconName: "tray.full.fill"
            )
            modelContext.insert(set)
            for card in cards { card.studySet = set }
        }
    }
}
