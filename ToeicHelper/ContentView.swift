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
    let userID: String

    @ObservedObject private var auth = AuthService.shared
    @ObservedObject private var router = DeepLinkRouter.shared

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Vocabulary.createdAt, order: .reverse) private var allVocabularies: [Vocabulary]

    @State private var searchText = ""
    @State private var dateFilter: DateFilter = .all
    @State private var customStartDate = Calendar.current.date(byAdding: .day, value: -7, to: .now)!
    @State private var customEndDate = Date.now
    @State private var presentedLessonID: Int?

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
        Group {
            #if os(macOS)
            macOSLayout
            #else
            iOSLayout
            #endif
        }
        .onChange(of: router.pendingRoute) { _, route in
            handle(route)
        }
        .onAppear {
            handle(router.pendingRoute)
        }
        .sheet(isPresented: presentedLessonIDBinding) {
            if let lessonID = presentedLessonID {
                NavigationStack {
                    ListeningLessonDetailView(lessonID: lessonID)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Đóng") { presentedLessonID = nil }
                            }
                        }
                }
            }
        }
    }

    /// Xử lý route đang chờ từ `DeepLinkRouter` (deep link hoặc bấm vào thông báo).
    /// `DeepLinkRouter.apply` đã tự chuyển `selectedTab`; ở đây chỉ cần xử lý phần điều hướng
    /// chi tiết hơn (mở sheet bài nghe) rồi tiêu thụ route.
    private func handle(_ route: DeepLinkRoute?) {
        guard let route else { return }
        switch route {
        case .lesson(let idString):
            if let id = Int(idString) {
                presentedLessonID = id
            }
        default:
            break
        }
        router.consumePendingRoute()
    }

    private var presentedLessonIDBinding: Binding<Bool> {
        Binding(
            get: { presentedLessonID != nil },
            set: { isPresented in
                if !isPresented { presentedLessonID = nil }
            }
        )
    }

    // MARK: - macOS Layout (NavigationSplitView: sidebar + detail)
    #if os(macOS)
    private var macOSLayout: some View {
        NavigationSplitView {
            List(selection: $router.selectedTab) {
                Label("Notepad", systemImage: "note.text")
                    .tag(AppTab.notepad)
                Label("Từ vựng", systemImage: "book.fill")
                    .tag(AppTab.vocabulary)
                Label("Flash Cards", systemImage: "rectangle.on.rectangle.angled")
                    .tag(AppTab.flashCards)
                Label("Nghe", systemImage: "headphones")
                    .tag(AppTab.listening)
                Label("Tài khoản", systemImage: "person.crop.circle")
                    .tag(AppTab.account)
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            macDetailView
                .navigationSplitViewColumnWidth(min: 500, ideal: 700)
        }
        .frame(minWidth: 900, minHeight: 560)
    }

    /// `AccountView` đã tự bọc `NavigationStack` bên trong; các mục khác cần bọc riêng ở đây
    /// vì chúng được viết cho môi trường đã có sẵn `NavigationStack` (như tab iOS).
    @ViewBuilder
    private var macDetailView: some View {
        switch router.selectedTab {
        case .notepad:
            NavigationStack {
                NotepadView()
                    .navigationTitle("Notepad")
            }
        case .vocabulary:
            NavigationStack {
                vocabularyListView
                    .navigationTitle("Từ vựng")
            }
        case .flashCards:
            NavigationStack {
                StudySetListView(userID: userID)
            }
        case .listening:
            NavigationStack {
                ListeningHomeView()
            }
        case .account:
            AccountView(auth: auth)
        }
    }
    #endif

    // MARK: - iOS Layout (Tab based)
    #if os(iOS)
    private var iOSLayout: some View {
        TabView(selection: $router.selectedTab) {
            NavigationStack {
                NotepadView()
                    .navigationTitle("Notepad")
                    .navigationBarTitleDisplayMode(.inline)
            }
            .tabItem {
                Label("Notepad", systemImage: "note.text")
            }
            .tag(AppTab.notepad)

            NavigationStack {
                vocabularyListView
                    .navigationTitle("Từ vựng")
                    .navigationBarTitleDisplayMode(.inline)
            }
            .tabItem {
                Label("Từ vựng", systemImage: "book.fill")
            }
            .tag(AppTab.vocabulary)

            NavigationStack {
                StudySetListView(userID: userID)
            }
            .tabItem {
                Label("Flash Cards", systemImage: "rectangle.on.rectangle.angled")
            }
            .tag(AppTab.flashCards)

            NavigationStack {
                ListeningHomeView()
            }
            .tabItem {
                Label("Nghe", systemImage: "headphones")
            }
            .tag(AppTab.listening)

            AccountView(auth: auth)
                .tabItem {
                    Label("Tài khoản", systemImage: "person.crop.circle")
                }
                .tag(AppTab.account)
        }
        .modifier(SidebarAdaptableTabViewModifier())
    }
    #endif

    // MARK: - iOS 18+ sidebar-adaptable tab bar (iPad hiện sidebar/top bar, iPhone giữ tab bar dưới)
    #if os(iOS)
    private struct SidebarAdaptableTabViewModifier: ViewModifier {
        func body(content: Content) -> some View {
            if #available(iOS 18.0, *) {
                content.tabViewStyle(.sidebarAdaptable)
            } else {
                content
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
    ContentView(userID: "preview-user")
        .modelContainer(for: Vocabulary.self, inMemory: true)
}
