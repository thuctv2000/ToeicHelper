import SwiftUI
import StoreKit

/// Paywall Premium dùng `SubscriptionStoreView` (StoreKit views, iOS 17 / macOS 14 trở lên).
/// Trình bày dạng sheet từ các điểm chạm trong app (vd. luyện Shadowing).
struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var entitlementStore: EntitlementStore

    private static let privacyPolicyURL = URL(string: "https://zipmaster.cc/toeichelper/privacy.html")!
    private static let termsOfUseURL = URL(string: "https://zipmaster.cc/toeichelper/terms.html")!

    var body: some View {
        NavigationStack {
            SubscriptionStoreView(productIDs: EntitlementStore.premiumProductIDs) {
                marketingContent
            }
            .subscriptionStoreControlStyle(.prominentPicker)
            .storeButton(.visible, for: .restorePurchases)
            .onInAppPurchaseCompletion { _, result in
                if case .success(.success) = result {
                    await entitlementStore.refresh()
                    if entitlementStore.isPremium {
                        dismiss()
                    }
                }
            }
            .navigationTitle("Premium")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                legalLinks
                    .padding(.horizontal)
                    .padding(.bottom, 8)
            }
        }
    }

    private var marketingContent: some View {
        VStack(spacing: 16) {
            Image(systemName: "waveform.badge.mic")
                .font(.largeTitle)
                .imageScale(.large)
                .foregroundStyle(.tint)

            Text("ToeicHelper Premium")
                .font(.title2.weight(.semibold))

            VStack(alignment: .leading, spacing: 8) {
                benefitRow("Chấm phát âm chi tiết từng từ")
                benefitRow("Điểm fluency")
                benefitRow("Ưu tiên tính năng mới")
            }
            .padding(.top, 4)
        }
        .padding()
        .frame(maxWidth: .infinity)
    }

    private func benefitRow(_ text: String) -> some View {
        Label(text, systemImage: "checkmark.circle.fill")
            .font(.subheadline)
            .foregroundStyle(.primary)
            .symbolRenderingMode(.hierarchical)
    }

    private var legalLinks: some View {
        HStack(spacing: 16) {
            Link("Điều khoản sử dụng", destination: Self.termsOfUseURL)
            Link("Chính sách quyền riêng tư", destination: Self.privacyPolicyURL)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
    }
}

#Preview {
    PaywallView()
        .environmentObject(EntitlementStore.shared)
}
