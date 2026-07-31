import AVFoundation
import Combine
#if os(iOS)
import MediaPlayer
#endif

/// Bọc AVPlayer để phát audio bài nghe (toàn bài hoặc từng câu), có cache file đơn giản.
/// Dùng chung cho ListeningLessonDetailView ở cả hai chế độ Nghe & Chép chính tả.
@MainActor
final class ListeningAudioPlayer: ObservableObject {
    @Published private(set) var isPlaying = false
    @Published private(set) var currentURLString: String?
    @Published private(set) var currentTime: Double = 0
    @Published private(set) var duration: Double = 0

    /// Tốc độ phát hiện tại (1.0 = bình thường). Đọc/ghi UserDefaults key "listeningPlaybackRate".
    @Published var playbackRate: Float = ListeningAudioPlayer.persistedRate() {
        didSet {
            UserDefaults.standard.set(playbackRate, forKey: Self.rateDefaultsKey)
            applyRateIfNeeded()
            updateNowPlayingInfo()
        }
    }

    /// Tốc độ áp cho riêng luồng phát hiện tại, KHÔNG ghi vào UserDefaults. Shadowing dùng để
    /// nghe chậm mà không đụng tốc độ mặc định người dùng đã đặt cho toàn app. `nil` = theo
    /// `playbackRate`.
    var transientRate: Float? {
        didSet { applyRateIfNeeded() }
    }

    /// Tốc độ thực sự đang áp dụng.
    private var effectiveRate: Float { transientRate ?? playbackRate }

    /// Khi bật, phát lại câu hiện tại từ đầu mỗi khi phát xong (dùng cho chế độ nghe từng câu).
    var loopEnabled = false

    /// Tiêu đề hiển thị trên màn hình khoá / Control Center. View gọi trước khi play().
    var nowPlayingTitle: String?

    private var player: AVPlayer?
    private var endObserver: NSObjectProtocol?
    private var timeObserverToken: Any?
    #if os(iOS)
    private var interruptionObserver: NSObjectProtocol?
    #endif
    private var onFinished: (() -> Void)?
    private var lastPlayedURLString: String?

    private let audioCache: ListeningAudioCache
    private static let rateDefaultsKey = "listeningPlaybackRate"

    #if os(iOS)
    // nonisolated(unsafe): chỉ đọc/ghi từ setup (MainActor) và deinit (nonisolated) tuần tự,
    // không có truy cập đồng thời thực sự nên an toàn.
    private nonisolated(unsafe) static var remoteCommandsConfigured = false
    #endif

    static func persistedRate() -> Float {
        let stored = UserDefaults.standard.float(forKey: rateDefaultsKey)
        return stored > 0 ? stored : 1.0
    }

    /// `audioCache` mặc định tạo instance mới — cache chỉ là view lên thư mục Caches chung
    /// nên nhiều instance vẫn nhất quán; inject được để test/điều khiển từ composition root.
    init(audioCache: ListeningAudioCache = ListeningAudioCache()) {
        self.audioCache = audioCache
        #if os(iOS)
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor in
                self?.handleInterruption(notification)
            }
        }
        setupRemoteCommandsIfNeeded()
        #endif
    }

    #if os(iOS)
    /// Xử lý gián đoạn (cuộc gọi đến, Siri...): tạm dừng khi bắt đầu, tự phát lại khi kết thúc nếu hệ thống cho phép.
    private func handleInterruption(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }

        switch type {
        case .began:
            player?.pause()
            isPlaying = false
            updateNowPlayingInfo()
        case .ended:
            if let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt {
                let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
                if options.contains(.shouldResume) {
                    player?.play()
                    applyRateIfNeeded()
                    isPlaying = true
                    updateNowPlayingInfo()
                }
            }
        @unknown default:
            break
        }
    }
    #endif

    func play(urlString: String, onFinished: (() -> Void)? = nil) {
        #if os(iOS)
        AudioSessionConfigurator.configureForPlaybackIfNeeded()
        #endif
        guard let remoteURL = URL(string: urlString) else { return }
        self.onFinished = onFinished
        self.lastPlayedURLString = urlString

        let playbackURL = audioCache.localURL(for: remoteURL) ?? remoteURL
        audioCache.prefetch(remoteURL)

        removeEndObserver()
        removeTimeObserver()
        let item = AVPlayerItem(url: playbackURL)
        let newPlayer = AVPlayer(playerItem: item)
        player = newPlayer
        currentURLString = urlString
        currentTime = 0
        duration = 0

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.loopEnabled, self.lastPlayedURLString != nil {
                    self.player?.seek(to: .zero)
                    self.player?.play()
                    self.applyRateIfNeeded()
                    self.updateNowPlayingInfo()
                    return
                }
                self.isPlaying = false
                self.onFinished?()
                self.updateNowPlayingInfo()
            }
        }

        addTimeObserver()

        newPlayer.play()
        applyRateIfNeeded()
        isPlaying = true

        // Duration có thể chưa sẵn sàng ngay; đọc async rồi cập nhật Now Playing.
        Task { @MainActor [weak self] in
            guard let self else { return }
            if let loadedDuration = try? await item.asset.load(.duration) {
                let seconds = loadedDuration.seconds
                if seconds.isFinite, seconds > 0 {
                    self.duration = seconds
                }
            }
            self.updateNowPlayingInfo()
        }
    }

    private func addTimeObserver() {
        guard let player else { return }
        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self else { return }
                self.currentTime = time.seconds.isFinite ? time.seconds : 0
                if let itemDuration = self.player?.currentItem?.duration.seconds,
                   itemDuration.isFinite, itemDuration > 0 {
                    self.duration = itemDuration
                }
            }
        }
    }

    private func removeTimeObserver() {
        if let timeObserverToken {
            player?.removeTimeObserver(timeObserverToken)
        }
        timeObserverToken = nil
    }

    /// Tua tới vị trí `seconds` (tự động kẹp trong khoảng [0, duration]).
    func seek(to seconds: Double) {
        guard let player else { return }
        let clamped = max(0, min(seconds, duration > 0 ? duration : seconds))
        let time = CMTime(seconds: clamped, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = clamped
        updateNowPlayingInfo()
    }

    /// Tua tương đối `secondsDelta` giây (âm để lùi), kẹp trong [0, duration].
    func skip(by secondsDelta: Double) {
        seek(to: currentTime + secondsDelta)
    }

    /// Áp lại tốc độ phát sau khi gọi play() (AVPlayer reset rate về 1.0 khi play() được gọi).
    private func applyRateIfNeeded() {
        guard let player, effectiveRate != 1.0 else { return }
        player.rate = effectiveRate
    }

    func togglePlayPause() {
        guard let player else { return }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            player.play()
            if effectiveRate != 1.0 {
                player.rate = effectiveRate
            }
            isPlaying = true
        }
        updateNowPlayingInfo()
    }

    func pause() {
        player?.pause()
        isPlaying = false
        updateNowPlayingInfo()
    }

    func stop() {
        player?.pause()
        player = nil
        isPlaying = false
        currentURLString = nil
        currentTime = 0
        duration = 0
        removeEndObserver()
        removeTimeObserver()
        clearNowPlayingInfo()
    }

    private func removeEndObserver() {
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        endObserver = nil
    }

    // MARK: - Now Playing / Remote Commands (iOS)

    #if os(iOS)
    private func setupRemoteCommandsIfNeeded() {
        guard !Self.remoteCommandsConfigured else { return }
        Self.remoteCommandsConfigured = true

        let center = MPRemoteCommandCenter.shared()

        center.playCommand.addTarget { [weak self] _ in
            guard let self, self.player != nil else { return .noActionableNowPlayingItem }
            if !self.isPlaying { self.togglePlayPause() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            guard let self, self.player != nil else { return .noActionableNowPlayingItem }
            if self.isPlaying { self.togglePlayPause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            guard let self, self.player != nil else { return .noActionableNowPlayingItem }
            self.togglePlayPause()
            return .success
        }
        center.skipForwardCommand.preferredIntervals = [5]
        center.skipForwardCommand.addTarget { [weak self] _ in
            guard let self, self.player != nil else { return .noActionableNowPlayingItem }
            self.skip(by: 5)
            return .success
        }
        center.skipBackwardCommand.preferredIntervals = [5]
        center.skipBackwardCommand.addTarget { [weak self] _ in
            guard let self, self.player != nil else { return .noActionableNowPlayingItem }
            self.skip(by: -5)
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let self, self.player != nil,
                  let positionEvent = event as? MPChangePlaybackPositionCommandEvent else {
                return .noActionableNowPlayingItem
            }
            self.seek(to: positionEvent.positionTime)
            return .success
        }
    }

    private func updateNowPlayingInfo() {
        guard player != nil else {
            clearNowPlayingInfo()
            return
        }
        var info: [String: Any] = [:]
        info[MPMediaItemPropertyTitle] = nowPlayingTitle ?? "ToeicHelper"
        info[MPMediaItemPropertyArtist] = "ToeicHelper"
        info[MPMediaItemPropertyPlaybackDuration] = duration
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? effectiveRate : 0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func clearNowPlayingInfo() {
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    /// Nonisolated vì được gọi từ deinit (không chạy trên MainActor); MPRemoteCommandCenter
    /// là API dùng chung toàn tiến trình nên an toàn để dọn dẹp ngoài actor.
    private nonisolated static func removeRemoteCommandTargets() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.removeTarget(nil)
        center.pauseCommand.removeTarget(nil)
        center.togglePlayPauseCommand.removeTarget(nil)
        center.skipForwardCommand.removeTarget(nil)
        center.skipBackwardCommand.removeTarget(nil)
        center.changePlaybackPositionCommand.removeTarget(nil)
    }
    #else
    // macOS: không có Now Playing/Remote Commands (MediaPlayer chỉ có trên iOS) - dùng no-op.
    private func updateNowPlayingInfo() {}
    private func clearNowPlayingInfo() {}
    #endif

    deinit {
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        if let timeObserverToken {
            player?.removeTimeObserver(timeObserverToken)
        }
        #if os(iOS)
        if let interruptionObserver {
            NotificationCenter.default.removeObserver(interruptionObserver)
        }
        Self.removeRemoteCommandTargets()
        Self.remoteCommandsConfigured = false
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        #endif
    }
}
