import Foundation
import AVFoundation

/// Đọc một file audio và rút ra đường bao biên độ để vẽ waveform.
///
/// Dùng `AVAssetReader` chứ không phải `AVAudioFile` vì bản gốc từ backend là file nén (mp3/m4a)
/// còn bản ghi của người dùng là `.caf` PCM — `AVAssetReader` decode được cả hai qua cùng một đường.
enum WaveformExtractor {

    /// Đường bao của một đoạn audio: biên độ đã chuẩn hoá + thời lượng thật.
    struct Envelope: Equatable {
        /// Biên độ mỗi cột, đã chuẩn hoá về 0...1 theo đỉnh của chính đoạn này.
        var amplitudes: [Float]
        /// Thời lượng thật (giây) — cần để vẽ hai đoạn trên cùng một trục thời gian.
        var duration: Double

        static let empty = Envelope(amplitudes: [], duration: 0)
        var isEmpty: Bool { amplitudes.isEmpty }
    }

    /// Số cột waveform trên mỗi giây audio. Đủ dày để thấy nhịp từng từ, đủ thưa để không tốn CPU.
    static let bucketsPerSecond = 40.0
    /// Trần số cột cho một câu, chặn trường hợp file dài bất thường.
    private static let maxBuckets = 1200

    /// Rút đường bao từ file. Trả `Envelope.empty` nếu không đọc được — waveform là phần phụ trợ,
    /// không được làm hỏng màn xem lại khi file thiếu hoặc hỏng.
    static func envelope(from url: URL) async -> Envelope {
        let asset = AVURLAsset(url: url)

        guard
            let duration = try? await asset.load(.duration),
            duration.isValid, duration.seconds.isFinite, duration.seconds > 0,
            let track = try? await asset.loadTracks(withMediaType: .audio).first
        else {
            return .empty
        }

        let seconds = duration.seconds
        let bucketCount = max(1, min(Int(seconds * bucketsPerSecond), maxBuckets))

        // Ép decode về mono 44.1kHz: nguồn thật là mp3 24kHz (TTS) hoặc .caf ở rate khác, mà việc
        // chia mẫu vào cột dựa trên `sampleRate` này. Không ép thì số frame thực không khớp và
        // toàn bộ âm thanh bị dồn vào phần đầu waveform, phần còn lại thành đường phẳng.
        let sampleRate = 44_100.0
        guard let reader = try? AVAssetReader(asset: asset) else { return .empty }
        let output = AVAssetReaderTrackOutput(
            track: track,
            outputSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: sampleRate,
                AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 32,
                AVLinearPCMIsFloatKey: true,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false
            ]
        )
        guard reader.canAdd(output) else { return .empty }
        reader.add(output)
        guard reader.startReading() else { return .empty }

        // Gom bình phương mẫu theo từng cột rồi lấy RMS: phản ánh độ to cảm nhận được tốt hơn
        // là lấy đỉnh, nên hình sóng bám theo trọng âm thay vì nhiễu nhọn.
        var sumOfSquares = [Double](repeating: 0, count: bucketCount)
        var counts = [Int](repeating: 0, count: bucketCount)
        var totalFrames = 0

        // Ước lượng tổng số frame để chia cột; đọc xong sẽ chuẩn lại nếu lệch.
        while let sampleBuffer = output.copyNextSampleBuffer() {
            guard let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) else {
                CMSampleBufferInvalidate(sampleBuffer)
                continue
            }
            let length = CMBlockBufferGetDataLength(blockBuffer)
            var data = [Float](repeating: 0, count: length / MemoryLayout<Float>.size)
            _ = data.withUnsafeMutableBytes { raw in
                CMBlockBufferCopyDataBytes(blockBuffer, atOffset: 0, dataLength: length, destination: raw.baseAddress!)
            }

            let framesInBuffer = data.count
            let expectedTotal = max(1, Int(seconds * sampleRate))
            for (offset, sample) in data.enumerated() {
                let frameIndex = totalFrames + offset
                let bucket = min(bucketCount - 1, frameIndex * bucketCount / expectedTotal)
                sumOfSquares[bucket] += Double(sample) * Double(sample)
                counts[bucket] += 1
            }
            totalFrames += framesInBuffer
            CMSampleBufferInvalidate(sampleBuffer)
        }

        guard reader.status == .completed || reader.status == .reading else { return .empty }

        var amplitudes = (0..<bucketCount).map { index -> Float in
            guard counts[index] > 0 else { return 0 }
            return Float((sumOfSquares[index] / Double(counts[index])).squareRoot())
        }

        // Chuẩn hoá theo đỉnh của chính đoạn này: người dùng nói nhỏ hơn bản gốc vẫn nhìn được
        // hình dạng nhịp điệu để so sánh, thay vì ra một đường gần như phẳng.
        guard let peak = amplitudes.max(), peak > 0 else { return .empty }
        amplitudes = amplitudes.map { min(1, $0 / peak) }

        return Envelope(amplitudes: amplitudes, duration: seconds)
    }
}
