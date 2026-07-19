import SwiftUI

/// Nút thêm 1 từ vựng (bài luyện nghe) vào bộ Flash Cards dùng chung; hiện dấu tick nếu đã có.
struct VocabAddButton: View {
    let vocab: ListeningVocab
    let repository: any FlashCardRepository

    var body: some View {
        if repository.contains(english: vocab.word, in: .listening) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
        } else {
            Button {
                repository.addCard(
                    english: vocab.word,
                    vietnamese: vocab.meaningVi,
                    phonetic: vocab.phonetic ?? "",
                    to: .listening
                )
            } label: {
                Image(systemName: "plus.circle")
                    .foregroundStyle(.tint)
            }
            .buttonStyle(.plain)
        }
    }
}
