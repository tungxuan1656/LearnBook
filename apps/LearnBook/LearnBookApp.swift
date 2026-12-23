import SwiftUI

@main
struct LearnBookApp: App {
    static let isUnitTestHost = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    var body: some Scene {
        #if os(macOS)
        Window(String(
            localized: "app.title", defaultValue: "LearnBook",
            bundle: L10n.bundle, locale: L10n.locale
        ), id: "main") {
            if !Self.isUnitTestHost {
                AppRoot()
                    .frame(minWidth: 420, minHeight: 480)
            }
        }
        .defaultSize(width: 960, height: 760)
        #else
        WindowGroup {
            // Hosted unit tests must not restore sessions or create production stores/services.
            if !Self.isUnitTestHost {
                AppRoot()
            }
        }
        #endif
    }
}
