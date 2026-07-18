import SwiftUI

/// Cache đơn giản cho trang thông báo gần nhất, dùng khi backend 503/offline.
private final class NotificationInboxCache {
    static let shared = NotificationInboxCache()

    private let fileManager = FileManager.default
    private let fileURL: URL

    private init() {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let directory = appSupport.appendingPathComponent("Notifications", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        fileURL = directory.appendingPathComponent("inbox.json")
    }

    func load() -> NotificationPage? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(NotificationPage.self, from: data)
    }

    func save(_ page: NotificationPage) {
        guard let data = try? JSONEncoder().encode(page) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

/// Màn hình hộp thư thông báo: tải danh sách từ backend, cache local để dùng khi mất mạng
/// hoặc backend trả 503 (chưa cấu hình Firebase), cho phép đánh dấu đã đọc và điều hướng deep link.
struct NotificationCenterView: View {
    @ObservedObject private var notificationService = NotificationService.shared
    @ObservedObject private var router = DeepLinkRouter.shared

    @State private var items: [NotificationItem] = []
    @State private var isLoading = false
    @State private var isShowingCachedNotice = false
    @State private var errorMessage: String?

    private let api = NotificationAPIClient.shared
    private let cache = NotificationInboxCache.shared

    var body: some View {
        Group {
            if items.isEmpty && isLoading {
                ProgressView("Đang tải thông báo...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if items.isEmpty {
                ContentUnavailableView {
                    Label("Chưa có thông báo", systemImage: "bell.slash")
                } description: {
                    Text(errorMessage ?? "Bạn sẽ thấy thông báo về nhắc học và nội dung mới ở đây.")
                }
            } else {
                List {
                    if isShowingCachedNotice {
                        Section {
                            Label("Đăng nhập Firebase để đồng bộ thông báo", systemImage: "icloud.slash")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Section {
                        ForEach(items) { item in
                            Button {
                                Task { await open(item) }
                            } label: {
                                NotificationRow(item: item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                #if os(iOS)
                .refreshable { await load(showSpinner: false) }
                #endif
            }
        }
        .navigationTitle("Thông báo")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Đọc tất cả") {
                    Task { await markAllRead() }
                }
                .disabled(items.allSatisfy { $0.read })
            }
        }
        .task {
            await load(showSpinner: true)
        }
    }

    private func load(showSpinner: Bool) async {
        if showSpinner { isLoading = true }
        defer { isLoading = false }

        if items.isEmpty, let cached = cache.load() {
            items = cached.items
            notificationService.setBadge(cached.unreadCount)
        }

        do {
            let page = try await api.fetchNotifications()
            items = page.items
            errorMessage = nil
            isShowingCachedNotice = false
            notificationService.setBadge(page.unreadCount)
            cache.save(page)
        } catch {
            if items.isEmpty {
                errorMessage = error.localizedDescription
            } else {
                isShowingCachedNotice = true
            }
        }
    }

    private func open(_ item: NotificationItem) async {
        if !item.read {
            if let index = items.firstIndex(where: { $0.id == item.id }) {
                items[index].read = true
                notificationService.setBadge(items.filter { !$0.read }.count)
            }
            do {
                try await api.markRead(id: item.id)
            } catch {
                print("NotificationCenterView: đánh dấu đã đọc thất bại - \(error.localizedDescription)")
            }
        }
        router.handle(deeplinkString: item.deeplink)
    }

    private func markAllRead() async {
        let previous = items
        items = items.map { item in
            var copy = item
            copy.read = true
            return copy
        }
        notificationService.setBadge(0)
        do {
            try await api.markAllRead()
        } catch {
            items = previous
            print("NotificationCenterView: đọc tất cả thất bại - \(error.localizedDescription)")
        }
    }
}

private struct NotificationRow: View {
    let item: NotificationItem

    private var category: NotificationCategory {
        NotificationCategory(rawValueOrGeneral: item.category)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: category.iconName)
                .foregroundStyle(.tint)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.subheadline.weight(item.read ? .regular : .semibold))
                Text(item.body)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Text(item.createdAt, format: .relative(presentation: .named))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            if !item.read {
                Circle()
                    .fill(.tint)
                    .frame(width: 8, height: 8)
                    .padding(.top, 6)
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    NavigationStack {
        NotificationCenterView()
    }
}
