import SwiftUI
import SwiftData

/// Màn gốc của tab Flash Cards: danh sách các bộ từ vựng.
struct StudySetListView: View {
    let userID: String

    @Environment(\.modelContext) private var modelContext
    @Environment(\.deps) private var deps
    @Query private var sets: [StudySet]
    @Query private var orphanCards: [FlashCard]
    @Query private var legacySets: [StudySet]

    @State private var showingBuiltIn = false
    @State private var showingCreate = false
    @State private var showingImport = false
    @State private var renamingSet: StudySet?
    @State private var renameText = ""

    init(userID: String) {
        self.userID = userID
        // Chỉ hiển thị bộ thuộc về user hiện tại.
        _sets = Query(
            filter: #Predicate<StudySet> { $0.ownerUserID == userID },
            sort: \StudySet.createdAt,
            order: .reverse
        )
        // Thẻ cũ chưa thuộc bộ nào (dữ liệu trước khi có StudySet).
        _orphanCards = Query(filter: #Predicate<FlashCard> { $0.studySet == nil })
        // Bộ cũ tạo trước khi có auth, chưa gắn owner.
        _legacySets = Query(filter: #Predicate<StudySet> { $0.ownerUserID == "" })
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
                        .contextMenu {
                            Button {
                                startRenaming(set)
                            } label: {
                                Label("Đổi tên", systemImage: "pencil")
                            }
                        }
                        .swipeActions(edge: .leading) {
                            Button {
                                startRenaming(set)
                            } label: {
                                Label("Đổi tên", systemImage: "pencil")
                            }
                            .tint(.blue)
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
                    Button {
                        showingImport = true
                    } label: {
                        Label("Import từ tài liệu", systemImage: "doc.text")
                    }
                } label: {
                    Label("Thêm", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showingBuiltIn) {
            NavigationStack { AddBuiltInSetView(modelContext: modelContext, userID: userID) }
        }
        .sheet(isPresented: $showingCreate) {
            NavigationStack { CreateStudySetView(modelContext: modelContext, userID: userID) }
        }
        // DocumentImportView tự giữ NavigationStack riêng (khác CreateStudySetView/AddBuiltInSetView),
        // nên không bọc thêm — bọc nữa sẽ ra hai thanh điều hướng lồng nhau.
        .sheet(isPresented: $showingImport) {
            DocumentImportView(modelContext: modelContext, userID: userID)
        }
        .alert("Đổi tên bộ", isPresented: renamingBinding) {
            TextField("Tên bộ", text: $renameText)
            Button("Hủy", role: .cancel) {}
            Button("Lưu") { commitRename() }
        }
        .onAppear {
            migrateOrphanCards()
            migrateLegacySets()
        }
    }

    private var renamingBinding: Binding<Bool> {
        Binding(get: { renamingSet != nil }, set: { if !$0 { renamingSet = nil } })
    }

    private func startRenaming(_ set: StudySet) {
        renameText = set.name
        renamingSet = set
    }

    private func commitRename() {
        guard let set = renamingSet else { return }
        deps.makeFlashCardRepository(modelContext).rename(set, to: renameText)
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
        let repository = deps.makeFlashCardRepository(modelContext)
        for index in offsets {
            repository.delete(sets[index])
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
                iconName: "tray.full.fill",
                ownerUserID: userID
            )
            modelContext.insert(set)
            for card in cards { card.studySet = set }
        }
    }

    /// Gán các bộ tạo trước khi có auth (ownerUserID rỗng) cho user hiện tại.
    private func migrateLegacySets() {
        guard !legacySets.isEmpty else { return }
        for set in legacySets { set.ownerUserID = userID }
        try? modelContext.save()
    }
}
