import Foundation
import Combine
import CryptoKit
import AuthenticationServices
#if canImport(FirebaseAuth)
import FirebaseAuth
#endif
#if canImport(GoogleSignIn)
import GoogleSignIn
#endif
#if os(iOS)
import UIKit
#endif

/// Trạng thái phiên đăng nhập hiện tại.
enum AuthState: Equatable {
    case unknown
    case signingIn
    case signedInAnonymous
    case signedIn
    case error(String)
}

/// Nhà cung cấp đăng nhập, dùng để hiển thị nhãn trong UI tài khoản.
enum AuthProviderLabel: String {
    case anonymous = "Tài khoản khách"
    case apple = "Apple"
    case google = "Google"
    case unknown = "Không xác định"
}

/// Quản lý toàn bộ vòng đời xác thực Firebase: đăng nhập ẩn danh tự động khi mở app,
/// liên kết (link) tài khoản ẩn danh với Apple/Google để giữ nguyên uid, và đăng xuất.
/// Khi chưa link package FirebaseAuth (`canImport` false), rơi về uid cố định để app vẫn chạy được.
@MainActor
final class AuthService: NSObject, ObservableObject {
    static let shared = AuthService()

    @Published private(set) var userID: String?
    @Published private(set) var isAnonymous: Bool = true
    @Published private(set) var displayName: String?
    @Published private(set) var email: String?
    @Published private(set) var photoURL: URL?
    @Published private(set) var providerLabel: AuthProviderLabel = .anonymous
    @Published private(set) var state: AuthState = .unknown
    @Published var lastErrorMessage: String?

    /// true khi Firebase thực sự khả dụng (package đã được link + đã cấu hình).
    let isFirebaseConfigured: Bool

    #if canImport(FirebaseAuth)
    private var authHandle: AuthStateDidChangeListenerHandle?
    #endif

    private var currentAppleNonce: String?

    private override init() {
        #if canImport(FirebaseAuth)
        self.isFirebaseConfigured = true
        #else
        self.isFirebaseConfigured = false
        #endif
        super.init()
    }

    // MARK: - Khởi động

    func signInIfNeeded() {
        #if canImport(FirebaseAuth)
        attachAuthListenerIfNeeded()
        if let user = Auth.auth().currentUser {
            updatePublishedState(from: user)
            return
        }
        signInAnonymously()
        #else
        userID = "local-preview-user"
        isAnonymous = true
        providerLabel = .anonymous
        state = .signedInAnonymous
        #endif
    }

    #if canImport(FirebaseAuth)
    private func attachAuthListenerIfNeeded() {
        guard authHandle == nil else { return }
        authHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            guard let self else { return }
            Task { @MainActor in
                if let user {
                    self.updatePublishedState(from: user)
                } else {
                    self.userID = nil
                }
            }
        }
    }

    private func updatePublishedState(from user: User) {
        userID = user.uid
        isAnonymous = user.isAnonymous
        displayName = user.displayName
        email = user.email
        photoURL = user.photoURL
        providerLabel = Self.providerLabel(for: user)
        state = user.isAnonymous ? .signedInAnonymous : .signedIn
    }

    private static func providerLabel(for user: User) -> AuthProviderLabel {
        if user.isAnonymous { return .anonymous }
        if let providerID = user.providerData.first?.providerID {
            if providerID.contains("apple") { return .apple }
            if providerID.contains("google") { return .google }
        }
        return .unknown
    }
    #endif

    private func signInAnonymously() {
        #if canImport(FirebaseAuth)
        state = .signingIn
        Auth.auth().signInAnonymously { [weak self] result, error in
            guard let self else { return }
            Task { @MainActor in
                if let error {
                    print("AuthService: đăng nhập ẩn danh thất bại - \(error.localizedDescription)")
                    self.state = .error(error.localizedDescription)
                    return
                }
                if let user = result?.user {
                    self.updatePublishedState(from: user)
                }
            }
        }
        #endif
    }

    // MARK: - Đăng xuất

    func signOut() {
        #if canImport(FirebaseAuth)
        #if canImport(GoogleSignIn)
        GIDSignIn.sharedInstance.signOut()
        #endif
        do {
            try Auth.auth().signOut()
        } catch {
            print("AuthService: đăng xuất thất bại - \(error.localizedDescription)")
        }
        userID = nil
        displayName = nil
        email = nil
        photoURL = nil
        providerLabel = .anonymous
        signInAnonymously()
        #else
        // Preview/no-Firebase mode: giả lập quay về tài khoản khách.
        userID = "local-preview-user"
        isAnonymous = true
        displayName = nil
        email = nil
        photoURL = nil
        providerLabel = .anonymous
        state = .signedInAnonymous
        #endif
    }

    // MARK: - Xoá tài khoản

    enum DeleteAccountError: Error {
        case requiresRecentLogin
        case other(Error)
    }

    /// Xoá bản ghi Firebase Auth của người dùng hiện tại. Nếu Firebase yêu cầu đăng nhập lại
    /// gần đây (`requiresRecentLogin`), trả lỗi riêng để UI hướng dẫn người dùng đăng nhập lại.
    /// Sau khi xoá thành công, tự động quay về phiên ẩn danh mới (giống `signOut`).
    func deleteFirebaseAccount() async throws {
        #if canImport(FirebaseAuth)
        guard let user = Auth.auth().currentUser else { return }
        do {
            try await user.delete()
        } catch {
            let nsError = error as NSError
            if nsError.code == AuthErrorCode.requiresRecentLogin.rawValue {
                throw DeleteAccountError.requiresRecentLogin
            }
            throw DeleteAccountError.other(error)
        }
        #if canImport(GoogleSignIn)
        GIDSignIn.sharedInstance.signOut()
        #endif
        userID = nil
        displayName = nil
        email = nil
        photoURL = nil
        providerLabel = .anonymous
        signInAnonymously()
        #else
        userID = "local-preview-user"
        isAnonymous = true
        displayName = nil
        email = nil
        photoURL = nil
        providerLabel = .anonymous
        state = .signedInAnonymous
        #endif
    }

    // MARK: - Sign in with Apple

    /// Sinh chuỗi nonce ngẫu nhiên, dùng để chống replay attack cho Sign in with Apple.
    func makeAppleNonce() -> String {
        let nonce = Self.randomNonceString()
        currentAppleNonce = nonce
        return nonce
    }

    func handleAppleSignIn(authorization: ASAuthorization) {
        #if canImport(FirebaseAuth)
        guard
            let appleIDCredential = authorization.credential as? ASAuthorizationAppleIDCredential,
            let nonce = currentAppleNonce,
            let appleIDToken = appleIDCredential.identityToken,
            let idTokenString = String(data: appleIDToken, encoding: .utf8)
        else {
            lastErrorMessage = "Không lấy được thông tin đăng nhập Apple"
            return
        }

        let credential = OAuthProvider.appleCredential(
            withIDToken: idTokenString,
            rawNonce: nonce,
            fullName: appleIDCredential.fullName
        )

        signIn(with: credential, fallbackDisplayName: fullName(from: appleIDCredential.fullName))
        #endif
    }

    private func fullName(from components: PersonNameComponents?) -> String? {
        guard let components else { return nil }
        let formatter = PersonNameComponentsFormatter()
        let name = formatter.string(from: components)
        return name.isEmpty ? nil : name
    }

    // MARK: - Sign in with Google

    func signInWithGoogle(presentingFrom presenter: AnyObject?) {
        #if canImport(FirebaseAuth) && canImport(GoogleSignIn)
        guard let clientID = FirebaseAppConfigurator.googleClientID else {
            lastErrorMessage = "Thiếu GoogleService-Info.plist (CLIENT_ID) để đăng nhập Google"
            return
        }
        #if os(iOS)
        guard let presentingViewController = presenter as? UIViewController else {
            lastErrorMessage = "Không tìm thấy màn hình để hiển thị đăng nhập Google"
            return
        }
        let config = GIDConfiguration(clientID: clientID)
        GIDSignIn.sharedInstance.configuration = config
        GIDSignIn.sharedInstance.signIn(withPresenting: presentingViewController) { [weak self] result, error in
            guard let self else { return }
            Task { @MainActor in
                if let error {
                    self.lastErrorMessage = error.localizedDescription
                    return
                }
                guard
                    let user = result?.user,
                    let idToken = user.idToken?.tokenString
                else {
                    self.lastErrorMessage = "Không lấy được token Google"
                    return
                }
                let credential = GoogleAuthProvider.credential(
                    withIDToken: idToken,
                    accessToken: user.accessToken.tokenString
                )
                self.signIn(with: credential, fallbackDisplayName: user.profile?.name)
            }
        }
        #else
        lastErrorMessage = "Đăng nhập Google hiện chỉ hỗ trợ trên iOS"
        #endif
        #else
        lastErrorMessage = "Firebase chưa được cấu hình"
        #endif
    }

    // MARK: - Liên kết / chuyển đổi tài khoản dùng chung

    #if canImport(FirebaseAuth)
    /// Nếu người dùng hiện tại là ẩn danh, thử `link(with:)` để giữ nguyên uid.
    /// Nếu credential đã được dùng cho tài khoản khác (`credentialAlreadyInUse`),
    /// rơi về `signIn(with:)` — chấp nhận đổi sang tài khoản đó.
    private func signIn(with credential: AuthCredential, fallbackDisplayName: String?) {
        state = .signingIn
        if let currentUser = Auth.auth().currentUser, currentUser.isAnonymous {
            currentUser.link(with: credential) { [weak self] result, error in
                guard let self else { return }
                Task { @MainActor in
                    if let error {
                        let nsError = error as NSError
                        if nsError.code == AuthErrorCode.credentialAlreadyInUse.rawValue {
                            self.finalSignIn(with: credential, fallbackDisplayName: fallbackDisplayName)
                        } else {
                            self.state = .error(error.localizedDescription)
                            self.lastErrorMessage = error.localizedDescription
                        }
                        return
                    }
                    if let user = result?.user {
                        self.applyFallbackNameIfNeeded(user: user, name: fallbackDisplayName)
                        self.updatePublishedState(from: user)
                    }
                }
            }
        } else {
            finalSignIn(with: credential, fallbackDisplayName: fallbackDisplayName)
        }
    }

    private func finalSignIn(with credential: AuthCredential, fallbackDisplayName: String?) {
        Auth.auth().signIn(with: credential) { [weak self] result, error in
            guard let self else { return }
            Task { @MainActor in
                if let error {
                    self.state = .error(error.localizedDescription)
                    self.lastErrorMessage = error.localizedDescription
                    return
                }
                if let user = result?.user {
                    self.applyFallbackNameIfNeeded(user: user, name: fallbackDisplayName)
                    self.updatePublishedState(from: user)
                }
            }
        }
    }

    private func applyFallbackNameIfNeeded(user: User, name: String?) {
        guard user.displayName == nil, let name, !name.isEmpty else { return }
        let changeRequest = user.createProfileChangeRequest()
        changeRequest.displayName = name
        changeRequest.commitChanges { _ in }
    }
    #endif

    // MARK: - Nonce helpers (SHA256, chuẩn theo tài liệu Firebase Sign in with Apple)

    private static func randomNonceString(length: Int = 32) -> String {
        precondition(length > 0)
        var randomBytes = [UInt8](repeating: 0, count: length)
        let errorCode = SecRandomCopyBytes(kSecRandomDefault, randomBytes.count, &randomBytes)
        if errorCode != errSecSuccess {
            fatalError("Không sinh được nonce ngẫu nhiên. OSStatus: \(errorCode)")
        }

        let charset: [Character] =
            Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")

        let nonce = randomBytes.map { byte in
            charset[Int(byte) % charset.count]
        }

        return String(nonce)
    }

    static func sha256(_ input: String) -> String {
        let inputData = Data(input.utf8)
        let hashedData = SHA256.hash(data: inputData)
        return hashedData.compactMap { String(format: "%02x", $0) }.joined()
    }
}

/// Đọc CLIENT_ID từ GoogleService-Info.plist khi có, dùng cho GoogleSignIn configuration.
enum FirebaseAppConfigurator {
    static var googleClientID: String? {
        guard
            let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
            let dict = NSDictionary(contentsOfFile: path),
            let clientID = dict["CLIENT_ID"] as? String
        else {
            return nil
        }
        return clientID
    }

    static var isGoogleServicePlistPresent: Bool {
        Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil
    }
}
