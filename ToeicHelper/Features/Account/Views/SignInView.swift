import SwiftUI
import AuthenticationServices
#if canImport(FirebaseAuth)
import FirebaseAuth
#endif
#if os(iOS)
import UIKit
#endif

/// Sheet đăng nhập: cho phép người dùng khách (ẩn danh) liên kết tài khoản với
/// Apple hoặc Google mà vẫn giữ nguyên uid/dữ liệu hiện có (khi có thể).
struct SignInView: View {
    @ObservedObject var auth: AuthService
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Image(systemName: "person.crop.circle.badge.checkmark")
                    .font(.system(size: 56))
                    .foregroundStyle(.tint)
                    .padding(.top, 32)

                VStack(spacing: 8) {
                    Text("Đăng nhập")
                        .font(.title2.bold())
                    Text("Liên kết tài khoản để đồng bộ dữ liệu học tập trên nhiều thiết bị.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }

                if !auth.isFirebaseConfigured {
                    Label("Firebase chưa được cấu hình", systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                        .padding(.horizontal)
                }

                VStack(spacing: 12) {
                    SignInWithAppleButton(.signIn) { request in
                        let nonce = auth.makeAppleNonce()
                        request.requestedScopes = [.fullName, .email]
                        request.nonce = AuthService.sha256(nonce)
                    } onCompletion: { result in
                        switch result {
                        case .success(let authorization):
                            auth.handleAppleSignIn(authorization: authorization)
                            dismiss()
                        case .failure(let error):
                            auth.lastErrorMessage = error.localizedDescription
                        }
                    }
                    .signInWithAppleButtonStyle(.black)
                    .frame(height: 48)
                    .disabled(!auth.isFirebaseConfigured)

                    Button {
                        auth.signInWithGoogle(presentingFrom: currentPresenter())
                        dismiss()
                    } label: {
                        HStack {
                            Image(systemName: "g.circle.fill")
                            Text("Đăng nhập với Google")
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                    }
                    .buttonStyle(.bordered)
                    .disabled(!auth.isFirebaseConfigured)
                }
                .padding(.horizontal, 24)

                if let message = auth.lastErrorMessage {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }

                Spacer()
            }
            .readableWidth()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }

    private func currentPresenter() -> AnyObject? {
        #if os(iOS)
        guard
            let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
            let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController
        else {
            return nil
        }
        var top = root
        while let presented = top.presentedViewController {
            top = presented
        }
        return top
        #else
        return nil
        #endif
    }
}

#Preview {
    SignInView(auth: AuthService.shared)
}
