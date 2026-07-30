import SwiftUI

struct VocabularyRowView: View {
    let vocab: Vocabulary

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(vocab.english)
                        .font(.headline)

                    if !vocab.phonetic.isEmpty {
                        Text(vocab.phonetic)
                            .font(.caption)
                            .foregroundStyle(.purple)
                    }

                    Button {
                        SpeechService.shared.speak(vocab.english)
                    } label: {
                        Image(systemName: "speaker.wave.2")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.blue)
                }

                Text(vocab.vietnamese)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if !vocab.apiTranslation.isEmpty && vocab.apiTranslation != vocab.vietnamese {
                    Text("Dịch máy: \(vocab.apiTranslation)")
                        .font(.caption)
                        .foregroundStyle(.blue.opacity(0.7))
                }
            }

            Spacer()

            Text(vocab.createdAt.formatted(date: .abbreviated, time: .shortened))
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }
}
