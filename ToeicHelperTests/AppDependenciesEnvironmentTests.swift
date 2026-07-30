import Testing
import SwiftUI
@testable import ToeicHelper

/// `@Entry` sinh ra `static var defaultValue` (computed), nên nếu default của `\.deps` là
/// `.live()` thì MỖI lần đọc ngoài cây đã inject sẽ dựng một container mới: view nhận
/// `ListeningStore`/`ProgressStore`/cache khác phần còn lại của app, và `live()` còn ghi đè
/// `NotificationService.shared.apiClient` như một side effect. Test này khoá lại điều đó.
@MainActor
struct AppDependenciesEnvironmentTests {

    @Test("default của \\.deps là một instance dùng chung, không dựng lại mỗi lần đọc")
    func defaultDepsIsShared() {
        let first = EnvironmentValues().deps
        let second = EnvironmentValues().deps
        #expect(first === second)
    }

    @Test("default của \\.deps chính là AppDependencies.shared")
    func defaultDepsIsTheSharedContainer() {
        #expect(EnvironmentValues().deps === AppDependencies.shared)
    }

    @Test("container inject vào environment thắng default")
    func injectedDepsOverridesDefault() {
        let injected = AppDependencies.live()
        var values = EnvironmentValues()
        values.deps = injected

        #expect(values.deps === injected)
        #expect(values.deps !== AppDependencies.shared)
    }
}
