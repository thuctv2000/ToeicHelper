# Thiết lập hệ thống thông báo (push + local) cho ToeicHelper

Tài liệu này mô tả các bước thủ công cần làm trên Apple Developer, Firebase Console,
Xcode và backend để bật thông báo đẩy (push, qua FCM) và thông báo local (nhắc học
hằng ngày). Code trong repo đã sẵn sàng cho cả hai trạng thái: có Firebase (build thật)
và không có Firebase (build xem trước / CI không có package) — mọi phần FCM được bọc
trong `#if canImport(FirebaseMessaging)`.

## Trạng thái hiện tại của repo

- Package `firebase-ios-sdk` đã được thêm vào `project.pbxproj` (dùng chung với FirebaseAuth,
  xem `SETUP-AUTH.md`). Product `FirebaseMessaging` đã được thêm vào target `ToeicHelper`:
  - `PBXBuildFile` cho `FirebaseMessaging in Frameworks`
  - `Frameworks` build phase của target `ToeicHelper` có entry `FirebaseMessaging in Frameworks`
  - `packageProductDependencies` của target `ToeicHelper` có `FirebaseMessaging`
  - `XCSwiftPackageProductDependency` cho `FirebaseMessaging` trỏ vào package `firebase-ios-sdk`
  - Đã build thành công (`BUILD SUCCEEDED`) cho cả `generic/platform=iOS Simulator` và `platform=macOS`.
- `ToeicHelper.entitlements` đã có `aps-environment = development`.
- `Info.plist` đã khai báo URL scheme `toeichelper` (`CFBundleURLTypes`).
- Code Swift đã đầy đủ:
  - `Models/NotificationItem.swift`: `NotificationItem`, `NotificationPage`, `NotificationCategory`.
  - `Services/NotificationAPIClient.swift`: gọi API device token + inbox thông báo.
  - `Services/NotificationService.swift`: xin quyền, lên lịch nhắc học, FCM delegate,
    `UNUserNotificationCenterDelegate` (điều hướng deep link khi bấm thông báo).
  - `DeepLinkRouter.swift`: parse `toeichelper://...` và điều hướng tab / mở bài học.
  - `Views/NotificationCenterView.swift`, `Views/NotificationSettingsView.swift`.
  - `ToeicHelperApp.swift`: `UIApplicationDelegateAdaptor` (iOS) forward APNs token cho
    `Messaging.messaging().apnsToken`; `.onOpenURL` gọi `DeepLinkRouter`.
  - `AccountView.swift`: link tới "Thông báo" (kèm badge unread) và "Cài đặt thông báo".

**Còn thiếu để chạy thật:** `GoogleService-Info.plist`, bật Cloud Messaging trên Firebase Console,
upload APNs Auth Key, bật capability Push Notifications trong Xcode, và backend cần
`FCM_CREDENTIALS_JSON` + `ADMIN_API_KEY`.

## 1. Tạo APNs Auth Key (yêu cầu Apple Developer Program trả phí — đã có)

1. Vào https://developer.apple.com/account/resources/authkeys/list
2. **Keys → (+)** → đặt tên (vd. `ToeicHelper APNs Key`) → tick **Apple Push Notifications
   service (APNs)** → **Continue → Register**.
3. Tải file `.p8` về (chỉ tải được **một lần duy nhất**, lưu cẩn thận).
4. Ghi lại: **Key ID** (10 ký tự, trên trang chi tiết key) và **Team ID** (góc trên bên phải
   trang Membership, hoặc trong Xcode → Signing & Capabilities).

## 2. Upload APNs Auth Key lên Firebase Console

1. Firebase Console → project `toeic-helper` (xem `SETUP-AUTH.md`) → **Project settings**
   → tab **Cloud Messaging**.
2. Mục **Apple app configuration** → **APNs Authentication Key** → **Upload**.
3. Chọn file `.p8` vừa tải, điền **Key ID** và **Team ID** → **Upload**.
4. Bật **Cloud Messaging API (V1)** nếu Firebase yêu cầu (thường tự bật khi tạo project mới).

## 3. Bật capability Push Notifications trong Xcode (thao tác thủ công bắt buộc)

Vì target dùng filesystem-synchronized group và `project.pbxproj` chỉnh tay dễ vỡ build,
capability này **phải bật qua Xcode UI** (không sửa trực tiếp pbxproj cho phần
`SystemCapabilities` / provisioning):

1. Mở `ToeicHelper.xcodeproj` trong Xcode.
2. Chọn target **ToeicHelper** → tab **Signing & Capabilities**.
3. Bấm **+ Capability** → chọn **Push Notifications**.
4. Xcode sẽ tự thêm entitlement `aps-environment` (đã có sẵn `development` trong repo;
   khi build Release/TestFlight, Xcode có thể cần đổi giá trị này — kiểm tra lại nếu gặp lỗi
   ký ứng dụng).
5. Bấm **+ Capability** lần nữa → chọn **Background Modes** → tick **Remote notifications**
   (khuyến nghị, để nhận silent push khi cần refresh dữ liệu nền).

## 4. Khai báo URL Types trong Xcode (nếu cần thêm/sửa sau này)

`Info.plist` trong repo đã có sẵn URL scheme `toeichelper`. Nếu cần thêm scheme khác hoặc
sửa qua UI thay vì sửa `Info.plist` tay:

1. Target **ToeicHelper** → tab **Info** → mục **URL Types** → bấm **+**.
2. **Identifier**: `com.lazypanda.ToeicHelper`, **URL Schemes**: `toeichelper`.
3. Xcode ghi thay đổi này vào `Info.plist` (không phải `project.pbxproj`) vì
   `GENERATE_INFOPLIST_FILE = NO` / dùng file Info.plist thủ công của target này — kiểm tra
   `INFOPLIST_FILE` trong build settings nếu Xcode không tìm thấy file.

## 5. Tải GoogleService-Info.plist

Xem bước 2 trong `SETUP-AUTH.md` — cùng một file `GoogleService-Info.plist` dùng chung cho
Auth và Messaging, đặt tại `ToeicHelper/GoogleService-Info.plist`.

## 6. Cấu hình backend

Backend (repo `TTS_dataset`, service đứng sau `localhost:8080` / production URL) cần các
biến môi trường sau để gửi push qua FCM và cho phép admin gửi thông báo thử nghiệm:

```
FCM_CREDENTIALS_JSON=<nội dung JSON của service account Firebase Admin SDK, base64 hoặc raw JSON>
ADMIN_API_KEY=<khoá bí mật để gọi endpoint admin gửi thông báo test>
```

Lấy service account JSON: Firebase Console → Project settings → **Service accounts** →
**Generate new private key**.

## 7. Kiểm thử end-to-end

1. Build và chạy app trên **thiết bị thật** (push không hoạt động trên Simulator).
2. Đăng nhập (không dùng tài khoản ẩn danh nếu backend yêu cầu; xem `SETUP-AUTH.md`).
3. Vào **Tài khoản → Cài đặt thông báo** → bấm **Bật thông báo** → Đồng ý.
4. Kiểm tra device token đã đăng ký qua log backend, hoặc gọi:

   ```bash
   curl -X GET "https://<backend-host>/api/v1/me/devices" \
     -H "Authorization: Bearer <ID_TOKEN>"
   ```

5. Gửi thông báo thử từ endpoint admin (ví dụ, điều chỉnh theo API thật của backend):

   ```bash
   curl -X POST "https://<backend-host>/api/v1/admin/notifications/send" \
     -H "X-Admin-Key: $ADMIN_API_KEY" \
     -H "Content-Type: application/json" \
     -d '{
           "user_id": "<uid>",
           "title": "Đến giờ luyện nghe TOEIC 🎧",
           "body": "Có bài nghe mới dành cho bạn!",
           "deeplink": "toeichelper://lesson/123",
           "category": "content"
         }'
   ```

6. Xác nhận: push xuất hiện trên thiết bị (app ở background) → bấm vào thông báo →
   app mở, điều hướng sang tab **Nghe** và mở sheet chi tiết bài nghe id `123`
   (qua `DeepLinkRouter` → `ContentView.handle(_:)`).
7. Vào **Tài khoản → Thông báo** để xem lại trong inbox, kiểm tra đếm chưa đọc (badge)
   giảm về 0 sau khi bấm **Đọc tất cả**.
