import Testing
import Foundation
import AVFoundation
@testable import ToeicHelper

/// Test `WaveformExtractor` trên file audio sinh thật (không mock AVFoundation) — mục đích của nó
/// là đọc được file thật, mock đi thì test không còn chứng minh điều gì.
struct WaveformExtractorTests {

    private func tempURL(ext: String = "caf") -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("waveform-tests", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("\(UUID().uuidString).\(ext)")
    }

    /// Ghi một file mono; `amplitudeAt` trả biên độ (0...1) theo thời điểm giây.
    /// `sampleRate` mặc định 44.1kHz nhưng cho phép đổi để test nguồn ở rate khác (TTS thật là 24kHz).
    private func writeTone(to url: URL, seconds: Double, sampleRate: Double = 44_100, amplitudeAt: (Double) -> Float) throws {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let file = try AVAudioFile(forWriting: url, settings: format.settings)

        let frameCount = AVAudioFrameCount(sampleRate * seconds)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount

        let channel = buffer.floatChannelData![0]
        for frame in 0..<Int(frameCount) {
            let time = Double(frame) / sampleRate
            let envelope = amplitudeAt(time)
            // Sóng sin 440Hz nhân với đường bao mong muốn.
            channel[frame] = envelope * sinf(Float(2 * Double.pi * 440 * time))
        }
        try file.write(from: buffer)
    }

    @Test func readsDurationAndProducesBuckets() async throws {
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        try writeTone(to: url, seconds: 1.0) { _ in 0.8 }

        let envelope = await WaveformExtractor.envelope(from: url)

        #expect(!envelope.isEmpty)
        #expect(abs(envelope.duration - 1.0) < 0.05)
        // ~40 cột mỗi giây.
        #expect(envelope.amplitudes.count > 30)
        #expect(envelope.amplitudes.count <= 45)
    }

    @Test func amplitudesAreNormalisedToOne() async throws {
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        // Nửa đầu nhỏ, nửa sau to: đỉnh phải chạm 1.0 sau khi chuẩn hoá.
        try writeTone(to: url, seconds: 1.0) { time in time < 0.5 ? 0.1 : 0.9 }

        let envelope = await WaveformExtractor.envelope(from: url)
        let peak = try #require(envelope.amplitudes.max())

        #expect(peak > 0.95)
        #expect(peak <= 1.0)
        #expect(envelope.amplitudes.allSatisfy { $0 >= 0 && $0 <= 1 })
    }

    @Test func envelopeFollowsLoudnessOverTime() async throws {
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        // Im lặng nửa đầu, to nửa sau — hình sóng phải phản ánh đúng thứ tự đó.
        try writeTone(to: url, seconds: 1.0) { time in time < 0.5 ? 0.0 : 0.9 }

        let envelope = await WaveformExtractor.envelope(from: url)
        let half = envelope.amplitudes.count / 2
        // Bỏ vài cột quanh ranh giới để tránh cột nằm vắt qua chỗ chuyển.
        let firstHalf = envelope.amplitudes[0..<(half - 2)]
        let secondHalf = envelope.amplitudes[(half + 2)...]

        #expect(firstHalf.allSatisfy { $0 < 0.1 })
        #expect(secondHalf.allSatisfy { $0 > 0.5 })
    }

    @Test func envelopeSpansWholeFileAt24kHz() async throws {
        // Regression: nguồn TTS thật là 24kHz. Nếu extractor giả định 44.1kHz thì mọi mẫu bị dồn
        // vào ~54% cột đầu, phần còn lại thành đường phẳng. To đều suốt bài phải cho cột hoạt động
        // ở cả đoạn cuối.
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        try writeTone(to: url, seconds: 2.0, sampleRate: 24_000) { _ in 0.8 }

        let envelope = await WaveformExtractor.envelope(from: url)
        #expect(!envelope.isEmpty)
        #expect(abs(envelope.duration - 2.0) < 0.05)

        // 1/4 cột cuối phải có hoạt động thật — đây là chỗ bug sample-rate làm phẳng.
        let lastQuarter = envelope.amplitudes.suffix(envelope.amplitudes.count / 4)
        #expect(lastQuarter.allSatisfy { $0 > 0.3 })
    }

    @Test func longerAudioGivesMoreBuckets() async throws {
        let shortURL = tempURL()
        let longURL = tempURL()
        defer {
            try? FileManager.default.removeItem(at: shortURL)
            try? FileManager.default.removeItem(at: longURL)
        }
        try writeTone(to: shortURL, seconds: 0.5) { _ in 0.7 }
        try writeTone(to: longURL, seconds: 2.0) { _ in 0.7 }

        let shortEnvelope = await WaveformExtractor.envelope(from: shortURL)
        let longEnvelope = await WaveformExtractor.envelope(from: longURL)

        // Số cột tỉ lệ với thời lượng — đây là điều kiện để vẽ hai đoạn trên cùng trục thời gian.
        #expect(longEnvelope.amplitudes.count > shortEnvelope.amplitudes.count * 3)
        #expect(longEnvelope.duration > shortEnvelope.duration * 3)
    }

    @Test func missingFileReturnsEmptyInsteadOfCrashing() async {
        let missing = tempURL()
        let envelope = await WaveformExtractor.envelope(from: missing)
        #expect(envelope.isEmpty)
        #expect(envelope.duration == 0)
    }

    @Test func silentFileReturnsEmpty() async throws {
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        try writeTone(to: url, seconds: 0.5) { _ in 0.0 }

        // Toàn im lặng thì không có đỉnh để chuẩn hoá — trả rỗng thay vì chia cho 0.
        let envelope = await WaveformExtractor.envelope(from: url)
        #expect(envelope.isEmpty)
    }
}
