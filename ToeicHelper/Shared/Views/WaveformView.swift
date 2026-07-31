import SwiftUI

/// Vẽ một đường bao biên độ thành dải cột đối xứng quanh trục giữa.
struct WaveformView: View {
    let amplitudes: [Float]
    var color: Color = .accentColor
    /// Biên độ tối thiểu để cột im lặng vẫn nhìn thấy được thành một đường mảnh.
    private let floorRatio: CGFloat = 0.04

    var body: some View {
        GeometryReader { geometry in
            let count = max(amplitudes.count, 1)
            let barWidth = geometry.size.width / CGFloat(count)
            let height = geometry.size.height

            Canvas { context, _ in
                for (index, amplitude) in amplitudes.enumerated() {
                    let ratio = max(floorRatio, CGFloat(amplitude))
                    let barHeight = ratio * height
                    let x = CGFloat(index) * barWidth
                    let rect = CGRect(
                        x: x,
                        y: (height - barHeight) / 2,
                        width: max(barWidth * 0.7, 0.5),
                        height: barHeight
                    )
                    context.fill(Path(roundedRect: rect, cornerRadius: barWidth * 0.35), with: .color(color))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// So sánh hai đường bao trên **cùng một trục thời gian**: đoạn dài hơn chiếm nhiều bề ngang hơn,
/// nên nhìn là thấy ngay mình đọc nhanh hay chậm hơn bản gốc — chuẩn hoá cả hai về cùng bề rộng
/// sẽ giấu mất đúng thông tin đó.
struct WaveformComparisonView: View {
    let original: WaveformExtractor.Envelope
    let recording: WaveformExtractor.Envelope

    private var longestDuration: Double {
        max(original.duration, recording.duration, 0.001)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            row(
                title: "Bản gốc",
                envelope: original,
                color: .secondary,
                systemImage: "speaker.wave.2.fill"
            )
            row(
                title: "Bạn đọc",
                envelope: recording,
                color: .accentColor,
                systemImage: "mic.fill"
            )

            if let hint = tempoHint {
                Text(hint)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    @ViewBuilder
    private func row(title: String, envelope: WaveformExtractor.Envelope, color: Color, systemImage: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Label(title, systemImage: systemImage)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if envelope.duration > 0 {
                    Text(String(format: "%.1fs", envelope.duration))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            GeometryReader { geometry in
                let fraction = envelope.duration / longestDuration
                WaveformView(amplitudes: envelope.amplitudes, color: color)
                    .frame(width: max(geometry.size.width * fraction, 1))
            }
            .frame(height: 34)
        }
    }

    /// Chỉ nói về nhịp khi chênh lệch đủ lớn để có ý nghĩa (>15%).
    private var tempoHint: String? {
        guard original.duration > 0, recording.duration > 0 else { return nil }
        let ratio = recording.duration / original.duration
        if ratio > 1.15 {
            return "Bạn đọc chậm hơn bản gốc — thử bám sát nhịp hơn."
        }
        if ratio < 0.85 {
            return "Bạn đọc nhanh hơn bản gốc — thử giữ nhịp như người bản xứ."
        }
        return nil
    }

    private var accessibilitySummary: String {
        guard original.duration > 0, recording.duration > 0 else {
            return "Chưa có dữ liệu sóng âm để so sánh"
        }
        return String(
            format: "Bản gốc dài %.1f giây, bạn đọc dài %.1f giây",
            original.duration, recording.duration
        )
    }
}
