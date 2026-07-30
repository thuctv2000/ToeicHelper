import Foundation
import Combine

/// Tab hiện có trong `ContentView` (dùng để điều hướng từ deep link / thông báo).
enum AppTab: Hashable {
    case notepad
    case vocabulary
    case flashCards
    case listening
    case account
}

/// Một điểm đến (route) mà app có thể điều hướng tới từ deep link hoặc khi bấm vào thông báo.
enum DeepLinkRoute: Equatable {
    case listeningHome
    case lesson(id: String)
    case studySet(id: String)
    case account
    case notifications
}

/// Phân tích và phát (publish) các đường dẫn `toeichelper://...` để điều hướng app.
///
/// Định dạng hỗ trợ:
///   toeichelper://tab/nghe            -> chuyển sang tab Nghe
///   toeichelper://tab/taikhoan        -> chuyển sang tab Tài khoản
///   toeichelper://lesson/<id>         -> mở chi tiết bài nghe <id>
///   toeichelper://studyset/<id>       -> mở bộ từ vựng <id>
///   toeichelper://notifications       -> mở màn hình danh sách thông báo
@MainActor
final class DeepLinkRouter: ObservableObject {
    static let shared = DeepLinkRouter()

    /// Route đang chờ xử lý; view quan sát giá trị này rồi tự reset về nil sau khi điều hướng xong.
    @Published var pendingRoute: DeepLinkRoute?
    @Published var selectedTab: AppTab = .listening

    private init() {}

    /// Xử lý một URL nhận được (từ `.onOpenURL` hoặc từ payload thông báo).
    func handle(url: URL) {
        guard let route = Self.parse(url: url) else { return }
        apply(route)
    }

    /// Xử lý deeplink string lấy từ payload thông báo (userInfo["deeplink"]).
    func handle(deeplinkString: String?) {
        guard let deeplinkString, let url = URL(string: deeplinkString) else { return }
        handle(url: url)
    }

    func apply(_ route: DeepLinkRoute) {
        switch route {
        case .listeningHome:
            selectedTab = .listening
            pendingRoute = route
        case .lesson:
            selectedTab = .listening
            pendingRoute = route
        case .studySet:
            selectedTab = .flashCards
            pendingRoute = route
        case .account:
            selectedTab = .account
            pendingRoute = route
        case .notifications:
            pendingRoute = route
        }
    }

    /// Gọi sau khi view đã tiêu thụ route để tránh điều hướng lặp lại.
    func consumePendingRoute() {
        pendingRoute = nil
    }

    static func parse(url: URL) -> DeepLinkRoute? {
        guard url.scheme?.lowercased() == "toeichelper" else { return nil }

        // toeichelper://tab/nghe -> host = "tab", path = "/nghe"
        let host = url.host?.lowercased() ?? ""
        let pathComponents = url.pathComponents.filter { $0 != "/" }

        switch host {
        case "tab":
            guard let tabName = pathComponents.first?.lowercased() else { return nil }
            switch tabName {
            case "nghe": return .listeningHome
            case "taikhoan": return .account
            default: return nil
            }
        case "lesson":
            guard let id = pathComponents.first else { return nil }
            return .lesson(id: id)
        case "studyset":
            guard let id = pathComponents.first else { return nil }
            return .studySet(id: id)
        case "notifications":
            return .notifications
        default:
            return nil
        }
    }
}
