import Foundation
#if os(iOS)
import AVFoundation

/// Cấu hình AVAudioSession cho phát audio (bài nghe + đọc từ vựng).
/// Không tồn tại trên macOS nên toàn bộ nội dung được bọc trong #if os(iOS).
enum AudioSessionConfigurator {
    private static var didConfigure = false

    /// Thiết lập category .playback + mode .spokenAudio và kích hoạt session.
    /// Idempotent: chỉ chạy thật sự ở lần gọi đầu tiên.
    static func configureForPlaybackIfNeeded() {
        guard !didConfigure else { return }
        didConfigure = true

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .spokenAudio)
            try session.setActive(true)
        } catch {
            print("AudioSessionConfigurator: không thể cấu hình AVAudioSession - \(error)")
        }
    }
}
#endif
