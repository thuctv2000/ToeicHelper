import SwiftUI

/// Tab "Tài khoản": hiển thị thông tin người dùng hiện tại (khách hoặc đã đăng nhập)
/// và cho phép đăng nhập / đăng xuất.
struct AccountView: View {
    @ObservedObject var auth: AuthService
    @ObservedObject private var notificationService = NotificationService.shared
    @State private var showingSignIn = false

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
            .navigationTitle("Tài khoản")
            .sheet(isPresented: $showingSignIn) {
                SignInView(auth: auth)
            }
        }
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
}
