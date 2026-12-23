import Foundation
@testable import LearnBook
import XCTest

final class TestHostTests: XCTestCase {
    func testHostedTestProcessBypassesProductionStartup() {
        XCTAssertTrue(LearnBookApp.isUnitTestHost)
    }

    func testStoragePathsAreIsolatedToLearnBook() {
        XCTAssertTrue(AppPaths.epubsRoot().path.hasSuffix("/learnbook/epubs"))
        XCTAssertTrue(AppPaths.pdfsRoot().path.hasSuffix("/learnbook/pdfs"))
        XCTAssertTrue(AppPaths.piSessionsSQLiteURL().path.hasSuffix("/learnbook/sessions/pi_sessions.sqlite"))
        XCTAssertEqual(KeychainService.defaultService, "com.tungxuan.learnbook")
    }

    func testHostBundleRegistersEPUBAndPDFDocumentTypes() {
        let docTypes = Bundle.main.object(forInfoDictionaryKey: "CFBundleDocumentTypes") as? [[String: Any]] ?? []
        let contentTypes = docTypes.flatMap { $0["LSItemContentTypes"] as? [String] ?? [] }
        XCTAssertTrue(contentTypes.contains("org.idpf.epub-container"))
        XCTAssertTrue(contentTypes.contains("com.adobe.pdf"))
    }

    func testHostBundleUsesLearnBookIdentity() {
        XCTAssertEqual(Bundle.main.bundleIdentifier, "com.tungxuan.learnbook")
        let displayName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        XCTAssertEqual(displayName, "LearnBook")
    }
}
