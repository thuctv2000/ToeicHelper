import Foundation
import SwiftData

@Model
final class Vocabulary {
    var english: String
    var vietnamese: String
    var phonetic: String
    var apiTranslation: String
    var createdAt: Date

    init(english: String, vietnamese: String, phonetic: String = "", apiTranslation: String = "", createdAt: Date = .now) {
        self.english = english
        self.vietnamese = vietnamese
        self.phonetic = phonetic
        self.apiTranslation = apiTranslation
        self.createdAt = createdAt
    }
}
