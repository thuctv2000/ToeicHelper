import Foundation
#if os(iOS)
import AVFoundation

/// Quản lý AVAudioSession cho chu trình Shadowing (ghi âm đè lên bài nghe).
/// Tách riêng khỏi AudioSessionConfigurator vì shadowing cần chuyển qua lại
/// giữa chế độ ghi âm (.playAndRecord) và chế độ phát (.playback) nhiều lần
/// trong một phiên, không phù hợp với flag idempotent của AudioSessionConfigurator.
/// Không tồn tại trên macOS nên toàn bộ nội dung được bọc trong #if os(iOS).
enum ShadowingAudioSession {
    /// Kích hoạt session cho ghi âm: category .playAndRecord, mode .spokenAudio,
    /// phát ra loa ngoài mặc định và cho phép tai nghe Bluetooth.
    static func activateRecording() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .playAndRecord,
                mode: .spokenAudio,
                options: [.defaultToSpeaker, .allowBluetooth]
            )
            try session.setActive(true)
        } catch {
            print("ShadowingAudioSession: không thể kích hoạt chế độ ghi âm - \(error)")
        }
    }

    /// Đưa session trở lại chế độ phát (.playback + .spokenAudio) sau khi ghi âm xong.
    /// Không đụng tới flag didConfigure của AudioSessionConfigurator.
    static func restorePlayback() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .spokenAudio)
            try session.setActive(true)
        } catch {
            print("ShadowingAudioSession: không thể khôi phục chế độ phát - \(error)")
        }
    }
}
#else
/// macOS chưa hỗ trợ shadowing - các hàm no-op để call site không cần ifdef.
enum ShadowingAudioSession {
    static func activateRecording() {}
    static func restorePlayback() {}
}
#endif
