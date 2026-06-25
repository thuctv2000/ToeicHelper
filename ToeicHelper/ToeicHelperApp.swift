import SwiftUI
import SwiftData

@main
struct ToeicHelperApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [Vocabulary.self, FlashCard.self, StudySet.self])
    }
}
