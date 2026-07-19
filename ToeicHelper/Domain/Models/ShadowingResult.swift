import Foundation

/// Kết quả shadowing tốt nhất đã lưu cho một câu trong bài nghe.
struct ShadowingSentenceResult: Codable, Equatable {
    var position: Int
    var assessment: PronunciationAssessment
    var recordingFileName: String?   // chỉ tên file trong Caches/ShadowingRecordings
    var attemptCount: Int
    var updatedAt: Date
}

/// Toàn bộ kết quả shadowing của một bài nghe, lưu thành 1 file JSON.
struct ShadowingLessonRecord: Codable {
    var lessonID: String
    var results: [Int: ShadowingSentenceResult]  // key = position, giữ best score
    var updatedAt: Date
}
