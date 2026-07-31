import SwiftUI

/// Tab "Tài khoản": hiển thị thông tin người dùng hiện tại (khách hoặc đã đăng nhập)
/// và cho phép đăng nhập / đăng xuất.
struct AccountView: View {
    @ObservedObject var auth: AuthService
    @EnvironmentObject private var progressStore: ProgressStore
    @EnvironmentObject private var entitlementStore: EntitlementStore
    @Environment(\.deps) private var deps
    @ObservedObject private var notificationService = NotificationService.shared
    @State private var showingSignIn = false
    @State private var showingPaywall = false
    @State private var showingDeleteConfirm = false
    @State private var isDeletingAccount = false
    @State private var deleteErrorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 16) {
                        avatar
                        VStack(alignment: .leading, spacing: 4) {
                            Text(primaryLabel)
                                .font(.headline)
                            if let secondary = secondaryLabel {
                                Text(secondary)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Text(auth.providerLabel.rawValue)
                                .font(.caption)
                                .foregroundStyle(.tint)
                        }
                    }
                    .padding(.vertical, 8)
                }

                premiumSection

                Section {
                    if auth.isAnonymous {
                        Button {
                            showingSignIn = true
                        } label: {
                            Label("Đăng nhập", systemImage: "person.crop.circle.badge.plus")
                        }
                    } else {
                        Button(role: .destructive) {
                            notificationService.unregisterDevice()
                            auth.signOut()
                        } label: {
                            Label("Đăng xuất", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    }

                    Button(role: .destructive) {
                        showingDeleteConfirm = true
                    } label: {
                        if isDeletingAccount {
                            HStack {
                                Label("Xoá tài khoản", systemImage: "trash")
                                Spacer()
                                ProgressView()
                            }
                        } else {
                            Label("Xoá tài khoản", systemImage: "trash")
                        }
                    }
                    .disabled(isDeletingAccount)
                }

                Section {
                    NavigationLink {
                        AppSettingsView()
                    } label: {
                        Label("Cài đặt chung", systemImage: "gearshape")
                    }
                }

                Section {
                    NavigationLink {
                        NotificationCenterView()
                    } label: {
                        HStack {
                            Label("Thông báo", systemImage: "bell")
                            Spacer()
                            if notificationService.unreadCount > 0 {
                                Text("\(notificationService.unreadCount)")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(.red))
                            }
                        }
                    }

                    NavigationLink {
                        NotificationSettingsView()
                    } label: {
                        Label("Cài đặt thông báo", systemImage: "bell.badge")
                    }
                }

                if !auth.isFirebaseConfigured {
                    Section {
                        Label("Firebase chưa được cấu hình. Xem SETUP-AUTH.md để bật đăng nhập thật.", systemImage: "info.circle")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                if let userID = auth.userID {
                    Section("Thông tin kỹ thuật") {
                        LabeledContent("User ID", value: userID)
                            .font(.caption)
                            .textSelection(.enabled)
                    }
                }
            }
            .readableWidth()
            .navigationTitle("Tài khoản")
            .sheet(isPresented: $showingSignIn) {
                SignInView(auth: auth)
            }
            .sheet(isPresented: $showingPaywall) {
                PaywallView()
            }
            .confirmationDialog(
                "Hành động này xoá vĩnh viễn tiến độ học và tài khoản, không hoàn tác được",
                isPresented: $showingDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button("Xoá tài khoản", role: .destructive) {
                    Task { await deleteAccount() }
                }
                Button("Huỷ", role: .cancel) {}
            }
            .alert(
                "Không thể xoá tài khoản",
                isPresented: Binding(
                    get: { deleteErrorMessage != nil },
                    set: { if !$0 { deleteErrorMessage = nil } }
                )
            ) {
                Button("Đã hiểu", role: .cancel) { deleteErrorMessage = nil }
            } message: {
                Text(deleteErrorMessage ?? "")
            }
        }
    }

    /// Điểm vào Premium duy nhất ngoài màn Shadowing — cũng là đường tới nút "Khôi phục giao dịch"
    /// (nằm trong `PaywallView`). Không đặt sau `#if os(iOS)` vì macOS không có Shadowing, nếu
    /// thiếu mục này thì trên macOS không có cách nào mua hoặc khôi phục gói.
    @ViewBuilder
    private var premiumSection: some View {
        Section {
            Button {
                showingPaywall = true
            } label: {
                HStack {
                    Label(
                        entitlementStore.isPremium ? "Quản lý gói Premium" : "Nâng cấp Premium",
                        systemImage: entitlementStore.isPremium ? "checkmark.seal.fill" : "sparkles"
                    )
                    Spacer()
                    Text(entitlementStore.isPremium ? "Đang hoạt động" : "Miễn phí")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        } footer: {
            if !entitlementStore.isPremium {
                Text("Premium mở khoá chấm phát âm chi tiết từng từ và điểm fluency khi luyện Shadowing.")
            }
        }
    }

    private func deleteAccount() async {
        isDeletingAccount = true
        defer { isDeletingAccount = false }

        do {
            try await deps.apiClient.deleteAccount()
        } catch {
            deleteErrorMessage = "Không thể xoá dữ liệu trên máy chủ: \(error.localizedDescription)"
            return
        }

        notificationService.unregisterDevice()

        do {
            try await auth.deleteFirebaseAccount()
        } catch AuthService.DeleteAccountError.requiresRecentLogin {
            deleteErrorMessage = "Vui lòng đăng nhập lại rồi thử xoá tài khoản"
            return
        } catch {
            deleteErrorMessage = "Không thể xoá tài khoản: \(error.localizedDescription)"
            return
        }

        progressStore.clearLocal()
        deps.listeningCache.clear()
        deps.audioCache.clear()
    }

    private var primaryLabel: String {
        if auth.isAnonymous {
            return "Tài khoản khách"
        }
        return auth.displayName ?? auth.email ?? "Người dùng"
    }

    private var secondaryLabel: String? {
        guard !auth.isAnonymous else { return nil }
        if auth.displayName != nil, let email = auth.email {
            return email
        }
        return nil
    }

    private var avatar: some View {
        Group {
            if let url = auth.photoURL {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    placeholderAvatar
                }
            } else {
                placeholderAvatar
            }
        }
        .frame(width: 56, height: 56)
        .clipShape(Circle())
    }

    private var placeholderAvatar: some View {
        Image(systemName: auth.isAnonymous ? "person.fill.questionmark" : "person.crop.circle.fill")
            .resizable()
            .scaledToFit()
            .foregroundStyle(.secondary)
            .padding(8)
            .background(Circle().fill(.quaternary))
    }
}

#Preview {
    AccountView(auth: AuthService.shared)
        .environmentObject(AppDependencies.live().progress)
        .environmentObject(EntitlementStore.shared)
}
