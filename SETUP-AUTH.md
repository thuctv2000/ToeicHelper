# Thiết lập Firebase Authentication cho ToeicHelper

Tài liệu này mô tả các bước thủ công cần làm trên Firebase Console và trong Xcode
để bật đăng nhập thật (Anonymous + Sign in with Apple + Sign in with Google).
Code trong repo đã sẵn sàng cho cả hai trạng thái: có Firebase (build thật) và
không có Firebase (build xem trước / CI không có package) — mọi thứ được bọc
trong `#if canImport(FirebaseAuth)` / `#if canImport(GoogleSignIn)`.

Trạng thái hiện tại của repo:
- Package SPM **đã được thêm** vào `ToeicHelper.xcodeproj/project.pbxproj`:
  - `firebase-ios-sdk` (https://github.com/firebase/firebase-ios-sdk) → product `FirebaseAuth`
  - `GoogleSignIn-iOS` (https://github.com/google/GoogleSignIn-iOS) → product `GoogleSignIn`, `GoogleSignInSwift`
  - Đã chạy `xcodebuild -resolvePackageDependencies` và `xcodebuild build` thành công (BUILD SUCCEEDED) cho cả iOS Simulator và macOS.
- `ToeicHelper/ToeicHelper.entitlements` đã có `com.apple.developer.applesignin = [Default]`
  và đã được gán vào `CODE_SIGN_ENTITLEMENTS` cho cả Debug/Release của target `ToeicHelper`.
- **Còn thiếu để chạy thật trên thiết bị/Firebase project thật:** file `GoogleService-Info.plist`,
  bật provider trên Firebase Console, và (nếu test Sign in with Apple trên thiết bị thật) một
  Apple Developer Team trả phí có bật capability Sign in with Apple.

## 1. Tạo Firebase project

1. Vào https://console.firebase.google.com → **Add project** → đặt tên (vd. `toeic-helper`).
2. Tắt Google Analytics nếu không cần (không bắt buộc cho Auth).

## 2. Thêm iOS app vào Firebase project

1. Trong project vừa tạo → **Add app** → chọn biểu tượng iOS.
2. **iOS bundle ID**: `com.lazypanda.ToeicHelper`
3. (Tuỳ chọn) App nickname: `ToeicHelper`
4. Tải file **GoogleService-Info.plist** và đặt vào thư mục `ToeicHelper/` (cùng cấp với
   `ToeicHelperApp.swift`). Vì target dùng filesystem-synchronized group, file sẽ tự động
   được Xcode nhận diện — không cần sửa `project.pbxproj`.
   - Đường dẫn chính xác: `ToeicHelper/GoogleService-Info.plist`
5. Bỏ qua bước "Add Firebase SDK" trên trang hướng dẫn của Firebase — package đã được
   thêm sẵn trong `project.pbxproj` của repo này.

## 3. Bật các phương thức đăng nhập trên Firebase Console

Vào **Build → Authentication → Sign-in method** và bật:

1. **Anonymous** — bật trực tiếp, không cần cấu hình thêm.
2. **Apple**
   - Bật provider "Apple".
   - Nếu muốn dùng thêm Sign in with Apple qua web/server-side, cần điền Services ID,
     Team ID, Key ID, Private key (lấy từ Apple Developer → Certificates, Identifiers & Profiles
     → Keys). Với luồng hiện tại (chỉ native iOS qua `ASAuthorizationAppleIDCredential`
     + `OAuthProvider.appleCredential`), các trường này **không bắt buộc** — chỉ cần bật
     provider là đủ.
3. **Google**
   - Bật provider "Google".
   - Chọn support email.
   - Sau khi bật, Firebase sẽ tạo/hiển thị **Web client ID** — không cần copy thủ công vì
     `GoogleSignIn` SDK sẽ đọc `CLIENT_ID` trực tiếp từ `GoogleService-Info.plist`
     (xem `FirebaseAppConfigurator.googleClientID` trong `AuthService.swift`).

## 4. Bật capability Sign in with Apple trong Xcode (cần chạy trên thiết bị thật)

Entitlement `com.apple.developer.applesignin` đã có sẵn trong
`ToeicHelper/ToeicHelper.entitlements` và đã được gán vào build settings
(`CODE_SIGN_ENTITLEMENTS`). Để capability này *thực sự có hiệu lực khi build/run trên
thiết bị thật* (không phải Simulator), cần:

1. Có **Apple Developer Program** (tài khoản trả phí) — capability Sign in with Apple
   không hoạt động với tài khoản free/personal team khi chạy trên thiết bị thật (Simulator
   vẫn build và chạy được vì code chỉ gọi `ASAuthorizationAppleIDProvider` — nhưng luồng
   đăng nhập Apple thật sự cần app ID có bật capability trên portal).
2. Trong Xcode: chọn target `ToeicHelper` → tab **Signing & Capabilities** → đảm bảo
   **Team** trỏ đúng team trả phí (project hiện có `DEVELOPMENT_TEAM = N5VJ7TQLY7`, cần
   đổi nếu dùng team khác).
3. Xcode sẽ tự động đăng ký capability "Sign in with Apple" lên App ID trên Apple Developer
   portal khi build với team hợp lệ (vì entitlement đã có sẵn trong file `.entitlements`).
   Nếu Xcode báo lỗi provisioning, vào **Signing & Capabilities → + Capability → Sign in
   with Apple** để Xcode tự sync lại.

## 5. Thêm URL scheme cho Google Sign-In (REVERSED_CLIENT_ID)

Target dùng `GENERATE_INFOPLIST_FILE = YES` (Xcode tự sinh Info.plist, không có file
Info.plist thủ công trong repo). `INFOPLIST_KEY_CFBundleURLTypes` không tồn tại như một
build setting đơn giản (URL types là cấu trúc lồng nhau), nên cách đơn giản và ổn định
nhất là làm thủ công trong Xcode UI:

1. Mở `GoogleService-Info.plist` vừa tải, copy giá trị **REVERSED_CLIENT_ID**
   (dạng `com.googleusercontent.apps.XXXXXXXXXXXX-yyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyy`).
2. Trong Xcode: chọn target `ToeicHelper` → tab **Info** → mục **URL Types** → bấm **+**.
   - **Identifier**: (để trống hoặc `com.lazypanda.ToeicHelper.google`)
   - **URL Schemes**: dán giá trị REVERSED_CLIENT_ID vừa copy.
   - **Role**: Editor.
3. Xcode sẽ tự thêm các khoá `INFOPLIST_KEY_CFBundleURLTypes*` cần thiết vào build
   settings của target (được lưu vào `project.pbxproj`), không cần tạo file Info.plist
   thủ công.

Nếu muốn cấu hình qua file thay vì UI: tạo `ToeicHelper/Info.plist` tối giản chỉ chứa
`CFBundleURLTypes` với scheme trên, rồi set `INFOPLIST_FILE = ToeicHelper/Info.plist`
và bỏ `GENERATE_INFOPLIST_FILE` — nhưng cách này phức tạp hơn và có thể xung đột với
các `INFOPLIST_KEY_*` hiện có trong `project.pbxproj`, nên khuyến khích dùng UI ở trên.

## 6. Biến môi trường backend

Backend (thư mục `TTS_dataset` / Go pipeline) xác thực Firebase ID token gửi từ app cần
biết project Firebase nào để verify token. Thêm vào file `.env` / cấu hình deploy của
backend:

```
FIREBASE_PROJECT_ID=<project-id-hiển-thị-trên-firebase-console>
```

Backend nên dùng Firebase Admin SDK (hoặc verify JWT bằng public keys của Google) để
kiểm tra `Authorization: Bearer <idToken>` mà `ListeningAPIClient` đã đính kèm trong mỗi
request (xem `ListeningAPIClient.swift` — hàm `currentIDToken()`).

## 7. Kiểm tra sau khi cấu hình

```
xcodebuild -project ToeicHelper.xcodeproj -scheme ToeicHelper \
  -destination 'generic/platform=iOS Simulator' build
```

Kỳ vọng: `** BUILD SUCCEEDED **`. Việc thiếu `GoogleService-Info.plist` KHÔNG làm build
lỗi — `FirebaseApp.configure()` chỉ được gọi khi `FirebaseAppConfigurator.isGoogleServicePlistPresent`
trả về true (xem `ToeicHelperApp.swift`), nên app vẫn chạy được ở chế độ ẩn danh cục bộ
nếu chưa cấu hình xong Firebase Console.
