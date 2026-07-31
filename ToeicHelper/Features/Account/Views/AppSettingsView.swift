import SwiftUI

/// Giá trị giao diện được lưu ở UserDefaults key "appAppearance": system|light|dark.
enum AppAppearance: String, CaseIterable {
    case system
    case light
    case dark

    var label: String {
        switch self {
        case .system: return "Hệ thống"
        case .light: return "Sáng"
        case .dark: return "Tối"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    static let defaultsKey = "appAppearance"

    static func current() -> AppAppearance {
        guard let raw = UserDefaults.standard.string(forKey: defaultsKey), let value = AppAppearance(rawValue: raw) else {
            return .system
        }
        return value
    }
}

private enum ConnectionCheckResult: Equatable {
    case idle
    case checking
    case success
    case failure(String)
}

/// Màn hình "Cài đặt chung": cấu hình máy chủ API, phát audio, bộ nhớ đệm, giao diện và thông tin ứng dụng.
struct AppSettingsView: View {
    @Environment(\.deps) private var deps
    /// Theo build config (DEBUG → localhost, RELEASE → production). Không hardcode localhost ở đây,
    /// nếu không bản release sẽ hiện địa chỉ máy dev và nút "Khôi phục mặc định" làm hỏng app.
    private static let defaultBaseURL = APIConfig.defaultBaseURLString
    private static let baseURLKey = APIConfig.baseURLDefaultsKey
    private static let autoPlayKey = "listeningAutoPlay"

    /// Đổi 2 URL này khi hosting chính sách quyền riêng tư / điều khoản sử dụng thay đổi.
    private static let privacyPolicyURL = URL(string: "https://zipmaster.cc/toeichelper/privacy.html")!
    private static let termsOfUseURL = URL(string: "https://zipmaster.cc/toeichelper/terms.html")!

    @State private var baseURLText: String = UserDefaults.standard.string(forKey: AppSettingsView.baseURLKey)
        .flatMap { $0.isEmpty ? nil : $0 } ?? AppSettingsView.defaultBaseURL
    @State private var baseURLError: String?
    @State private var connectionCheck: ConnectionCheckResult = .idle

    @State private var playbackRate: Double = Double(ListeningAudioPlayer.persistedRate())
    @State private var autoPlayEnabled: Bool = UserDefaults.standard.bool(forKey: AppSettingsView.autoPlayKey)

    @State private var audioCacheSize: Int64 = 0
    @State private var jsonCacheSize: Int64 = 0
    @State private var showingClearAudioAlert = false
    @State private var showingClearDataAlert = false

    @AppStorage(AppAppearance.defaultsKey) private var appearanceRaw: String = AppAppearance.system.rawValue

    private static let speedOptions: [Double] = [0.5, 0.75, 1.0, 1.25, 1.5]

    var body: some View {
        List {
            #if DEBUG
            serverSection
            #endif
            playbackSection
            cacheSection
            appearanceSection
            aboutSection
        }
        .readableWidth()
        .navigationTitle("Cài đặt chung")
        .onAppear { refreshCacheSizes() }
        .alert("Xoá cache audio?", isPresented: $showingClearAudioAlert) {
            Button("Huỷ", role: .cancel) {}
            Button("Xoá", role: .destructive) {
                deps.audioCache.clear()
                refreshCacheSizes()
            }
        } message: {
            Text("Toàn bộ file audio đã tải sẽ bị xoá. Bài học sẽ tải lại audio khi cần.")
        }
        .alert("Xoá cache dữ liệu?", isPresented: $showingClearDataAlert) {
            Button("Huỷ", role: .cancel) {}
            Button("Xoá", role: .destructive) {
                deps.listeningCache.clear()
                refreshCacheSizes()
            }
        } message: {
            Text("Danh sách bài học và chi tiết đã lưu ngoại tuyến sẽ bị xoá.")
        }
    }

    // MARK: - Máy chủ

    private var serverSection: some View {
        Section("Máy chủ") {
            VStack(alignment: .leading, spacing: 4) {
                TextField(Self.defaultBaseURL, text: $baseURLText)
                    #if os(iOS)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    #endif
                    .autocorrectionDisabled()
                    .onChange(of: baseURLText) { _, newValue in
                        validateAndSave(newValue)
                    }
                if let baseURLError {
                    Text(baseURLError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            Button("Khôi phục mặc định") {
                baseURLText = AppSettingsView.defaultBaseURL
                validateAndSave(baseURLText)
            }

            Button {
                Task { await checkConnection() }
            } label: {
                HStack {
                    Text("Kiểm tra kết nối")
                    Spacer()
                    connectionStatusView
                }
            }
            .disabled(connectionCheck == .checking)
        }
    }

    @ViewBuilder
    private var connectionStatusView: some View {
        switch connectionCheck {
        case .idle:
            EmptyView()
        case .checking:
            ProgressView()
                #if os(macOS)
                .controlSize(.small)
                #endif
        case .success:
            Label("Kết nối OK", systemImage: "checkmark.circle.fill")
                .labelStyle(.iconOnly)
                .foregroundStyle(.green)
        case .failure(let message):
            Label(message, systemImage: "xmark.circle.fill")
                .labelStyle(.iconOnly)
                .foregroundStyle(.red)
        }
    }

    private func validateAndSave(_ value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            baseURLError = "URL không được để trống"
            return
        }
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https", url.host != nil else {
            baseURLError = "URL không hợp lệ (cần http:// hoặc https://)"
            return
        }
        baseURLError = nil
        UserDefaults.standard.set(trimmed, forKey: AppSettingsView.baseURLKey)
    }

    private func checkConnection() async {
        connectionCheck = .checking
        let base = UserDefaults.standard.string(forKey: AppSettingsView.baseURLKey).flatMap { $0.isEmpty ? nil : $0 } ?? AppSettingsView.defaultBaseURL
        guard let baseURL = URL(string: base) else {
            connectionCheck = .failure("URL không hợp lệ")
            return
        }
        let healthURL = baseURL.appendingPathComponent("healthz")

        var request = URLRequest(url: healthURL)
        request.timeoutInterval = 5

        let session = URLSession(configuration: {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 5
            config.timeoutIntervalForResource = 5
            return config
        }())

        do {
            let (_, response) = try await session.data(for: request)
            if let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) {
                connectionCheck = .success
            } else {
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                connectionCheck = .failure("Lỗi máy chủ (\(code))")
            }
        } catch {
            connectionCheck = .failure("Không kết nối được")
        }
    }

    // MARK: - Phát audio

    private var playbackSection: some View {
        Section("Phát audio") {
            Picker("Tốc độ mặc định", selection: $playbackRate) {
                ForEach(AppSettingsView.speedOptions, id: \.self) { rate in
                    Text(speedLabel(rate)).tag(rate)
                }
            }
            .onChange(of: playbackRate) { _, newValue in
                UserDefaults.standard.set(Float(newValue), forKey: "listeningPlaybackRate")
            }

            Toggle("Tự phát khi mở bài", isOn: $autoPlayEnabled)
                .onChange(of: autoPlayEnabled) { _, newValue in
                    UserDefaults.standard.set(newValue, forKey: AppSettingsView.autoPlayKey)
                }
        }
    }

    private func speedLabel(_ rate: Double) -> String {
        rate == rate.rounded() ? String(format: "%.0fx", rate) : String(format: "%.2gx", rate)
    }

    // MARK: - Bộ nhớ đệm

    private var cacheSection: some View {
        Section("Bộ nhớ đệm") {
            LabeledContent("Cache audio", value: Self.formatBytes(audioCacheSize))
            LabeledContent("Cache dữ liệu", value: Self.formatBytes(jsonCacheSize))

            Button("Xoá cache audio", role: .destructive) {
                showingClearAudioAlert = true
            }
            Button("Xoá cache dữ liệu", role: .destructive) {
                showingClearDataAlert = true
            }
        }
    }

    private func refreshCacheSizes() {
        let audioCache = deps.audioCache
        let jsonCache = deps.listeningCache
        Task.detached(priority: .utility) {
            let audioSize = audioCache.totalSize()
            let jsonSize = jsonCache.totalSize()
            await MainActor.run {
                self.audioCacheSize = audioSize
                self.jsonCacheSize = jsonSize
            }
        }
    }

    private static func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        return formatter.string(fromByteCount: bytes)
    }

    // MARK: - Giao diện

    private var appearanceSection: some View {
        Section("Giao diện") {
            Picker("Giao diện", selection: $appearanceRaw) {
                ForEach(AppAppearance.allCases, id: \.self) { option in
                    Text(option.label).tag(option.rawValue)
                }
            }
        }
    }

    // MARK: - Về ứng dụng

    private var aboutSection: some View {
        Section("Về ứng dụng") {
            LabeledContent("Phiên bản", value: "\(appVersion) (\(appBuild))")
            #if DEBUG
            LabeledContent("Firebase project", value: firebaseProjectID)
            #endif
            Link("Chính sách quyền riêng tư", destination: AppSettingsView.privacyPolicyURL)
            Link("Điều khoản sử dụng", destination: AppSettingsView.termsOfUseURL)
        }
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }

    private var appBuild: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
    }

    private var firebaseProjectID: String {
        guard
            let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
            let dict = NSDictionary(contentsOfFile: path),
            let projectID = dict["PROJECT_ID"] as? String
        else {
            return "Chưa cấu hình"
        }
        return projectID
    }
}

#Preview {
    NavigationStack {
        AppSettingsView()
    }
}
