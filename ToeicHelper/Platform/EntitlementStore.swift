import Combine
import Foundation
import StoreKit

/// Nguồn sự thật duy nhất cho trạng thái Premium của người dùng, dựa trên StoreKit 2.
///
/// - Đọc `Transaction.currentEntitlements` lúc khởi tạo để nạp trạng thái đã mua trước đó
///   (khôi phục tự động, không cần bấm "Khôi phục giao dịch").
/// - Lắng nghe `Transaction.updates` để cập nhật realtime khi mua mới, gia hạn, hoàn tiền,
///   hoặc đồng bộ từ thiết bị khác (Ask to Buy, Family Sharing, ...).
@MainActor
final class EntitlementStore: ObservableObject {
    static let shared = EntitlementStore()

    /// Product ID của các gói thuộc subscription group "Premium".
    static let monthlyProductID = "com.lazypanda.toeichelper.premium.monthly"
    static let yearlyProductID = "com.lazypanda.toeichelper.premium.yearly"
    static let premiumProductIDs: Set<String> = [monthlyProductID, yearlyProductID]

    @Published private(set) var isPremium: Bool = false

    private var updatesTask: Task<Void, Never>?

    private init() {
        // Nạp trạng thái entitlement hiện có (từ lần mua trước / khôi phục ngầm).
        Task { await refresh() }

        // Lắng nghe thay đổi giao dịch xảy ra khi app đang chạy (mua mới, gia hạn, hoàn tiền...).
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                guard let self else { return }
                if case .verified(let transaction) = update {
                    await transaction.finish()
                }
                await self.refresh()
            }
        }
    }

    deinit {
        updatesTask?.cancel()
    }

    /// Đọc lại toàn bộ entitlement hiện tại và cập nhật `isPremium`. Gọi sau khi mua/khôi phục xong.
    func refresh() async {
        var hasActivePremium = false

        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            guard Self.premiumProductIDs.contains(transaction.productID) else { continue }
            guard transaction.revocationDate == nil else { continue }
            if let expirationDate = transaction.expirationDate, expirationDate < Date() {
                continue
            }
            hasActivePremium = true
            break
        }

        #if DEBUG
        // Escape hatch để test UI Premium mà không cần mua thật: bật bằng
        // `UserDefaults.standard.set(true, forKey: "debugForcePremium")` (vd. trong màn debug menu).
        let debugForced = UserDefaults.standard.bool(forKey: "debugForcePremium")
        hasActivePremium = hasActivePremium || debugForced
        #endif

        isPremium = hasActivePremium
    }
}
