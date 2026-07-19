import Foundation
import AVFoundation

/// Chuyển file audio ghi âm (thường .caf, PCM float 48kHz theo format của inputNode) sang
/// WAV PCM 16-bit mono 16kHz — định dạng backend/Azure Pronunciation Assessment yêu cầu.
enum AudioWAVConverter {
    enum ConversionError: LocalizedError {
        case cannotOpenSource
        case formatUnsupported
        case converterCreationFailed
        case conversionFailed(String)
        case cannotCreateOutputFile

        var errorDescription: String? {
            switch self {
            case .cannotOpenSource: return "Không mở được file ghi âm"
            case .formatUnsupported: return "Định dạng âm thanh không hỗ trợ"
            case .converterCreationFailed: return "Không tạo được bộ chuyển đổi âm thanh"
            case .conversionFailed(let message): return "Lỗi chuyển đổi âm thanh: \(message)"
            case .cannotCreateOutputFile: return "Không tạo được file WAV đầu ra"
            }
        }
    }

    /// Đích: PCM 16-bit, mono, 16kHz, little-endian — chuẩn của Azure Speech.
    private static let targetSampleRate: Double = 16_000
    private static let targetChannels: AVAudioChannelCount = 1

    /// Convert `sourceURL` (bất kỳ định dạng AVAudioFile đọc được) thành file WAV tại `destinationURL`.
    /// Trả về `destinationURL` khi thành công.
    @discardableResult
    static func convertToWAV(sourceURL: URL, destinationURL: URL) throws -> URL {
        guard let sourceFile = try? AVAudioFile(forReading: sourceURL) else {
            throw ConversionError.cannotOpenSource
        }

        let sourceFormat = sourceFile.processingFormat

        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: targetSampleRate,
            channels: targetChannels,
            interleaved: true
        ) else {
            throw ConversionError.formatUnsupported
        }

        guard let converter = AVAudioConverter(from: sourceFormat, to: targetFormat) else {
            throw ConversionError.converterCreationFailed
        }

        let outputSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: targetSampleRate,
            AVNumberOfChannelsKey: targetChannels,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false
        ]

        guard let outputFile = try? AVAudioFile(forWriting: destinationURL, settings: outputSettings, commonFormat: .pcmFormatInt16, interleaved: true) else {
            throw ConversionError.cannotCreateOutputFile
        }

        let sourceFrameCount = AVAudioFrameCount(sourceFile.length)
        guard sourceFrameCount > 0,
              let sourceBuffer = AVAudioPCMBuffer(pcmFormat: sourceFormat, frameCapacity: sourceFrameCount) else {
            throw ConversionError.formatUnsupported
        }

        do {
            try sourceFile.read(into: sourceBuffer)
        } catch {
            throw ConversionError.conversionFailed(error.localizedDescription)
        }

        let ratio = targetSampleRate / sourceFormat.sampleRate
        let outputFrameCapacity = AVAudioFrameCount((Double(sourceBuffer.frameLength) * ratio).rounded(.up)) + 1024
        guard let outputBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outputFrameCapacity) else {
            throw ConversionError.formatUnsupported
        }

        var sourceConsumed = false
        var conversionError: NSError?
        let status = converter.convert(to: outputBuffer, error: &conversionError) { _, inputStatus in
            if sourceConsumed {
                inputStatus.pointee = .noDataNow
                return nil
            }
            sourceConsumed = true
            inputStatus.pointee = .haveData
            return sourceBuffer
        }

        if status == .error {
            throw ConversionError.conversionFailed(conversionError?.localizedDescription ?? "unknown")
        }

        do {
            try outputFile.write(from: outputBuffer)
        } catch {
            throw ConversionError.conversionFailed(error.localizedDescription)
        }

        return destinationURL
    }
}
