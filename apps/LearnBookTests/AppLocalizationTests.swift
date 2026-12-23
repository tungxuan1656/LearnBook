import Foundation
@testable import LearnBook
import Observation
import os
import Testing

@Suite(.serialized)
@MainActor
struct AppLocalizationTests {
    private func withRestoredLanguage(_ body: () async throws -> Void) async rethrows {
        let previous = AppLocalization.shared.language
        defer { AppLocalization.shared.setLanguage(previous) }
        try await body()
    }

    private func assertVietnameseBaseline(aiSettingsVM: AISettingsViewModel) {
        #expect(AppLocalization.currentLanguage == .vietnamese)
        #expect(LibraryFilter.all.title == "Tất cả")
        #expect(ReadingTheme.sach.title == "Sách")
        #expect(ReadingTheme.dem.title == "Đêm")
        #expect(EPUBTextAlignment.original.title == "Mặc định")
        #expect(aiSettingsVM.activeSummaryText == "OpenAI · Chưa chọn mô hình")
        #expect(AIThinkingLevel.off.displayName == "Tắt")
        #expect(StudyPromptPresetID.qaTutor.displayName == "Hỏi đáp & Gia sư")
        #expect(StudyAnswerView.title == "Viết câu trả lời")
        #expect(SettingsView.appVersionSummary.hasPrefix("Phiên bản "))
    }

    private func assertEnglishUI(aiSettingsVM: AISettingsViewModel) {
        #expect(AppLocalization.currentLanguage == .english)
        #expect(LibraryFilter.all.title == "All")
        #expect(ReadingTheme.sach.title == "Book")
        #expect(ReadingTheme.dem.title == "Night")
        #expect(EPUBTextAlignment.original.title == "Default")
        #expect(aiSettingsVM.activeSummaryText == "OpenAI · No model selected")
        #expect(AIThinkingLevel.off.displayName == "Off")
        #expect(AIThinkingLevel.xhigh.displayName == "Extra High")
        #expect(StudyPromptPresetID.qaTutor.displayName == "Q&A & Tutor")
        #expect(StudyAnswerView.title == "Write Answer")
        #expect(SettingsView.appVersionSummary.hasPrefix("Version "))
    }

    @Test func systemDefaultMatchesPreferredLanguagesAndFallsBackToEnglish() {
        #expect(AppLanguage.systemDefault(preferredLanguages: ["en-US", "vi-VN"]) == .english)
        #expect(AppLanguage.systemDefault(preferredLanguages: ["vi-VN", "en-US"]) == .vietnamese)
        #expect(AppLanguage.systemDefault(preferredLanguages: ["vi"]) == .vietnamese)
        #expect(AppLanguage.systemDefault(preferredLanguages: ["ja-JP", "fr-FR"]) == .english)
        #expect(AppLanguage.systemDefault(preferredLanguages: ["ja-JP", "vi-VN"]) == .vietnamese)
        #expect(AppLanguage.systemDefault(preferredLanguages: []) == .english)
    }

    @Test func freshDefaultsFollowsSystemLanguageAndPersistsExplicitChoiceAcrossRelaunch() throws {
        let suiteName = "learnbook-lang-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // First launch on a Vietnamese device follows Vietnamese without pinning appLanguage on save().
        let viFirstLaunch = SettingsStore(
            userDefaults: defaults, notificationCenter: NotificationCenter(), preferredLanguages: ["vi-VN", "en-US"]
        )
        #expect(viFirstLaunch.appLanguage == .vietnamese)
        viFirstLaunch.save()
        #expect(defaults.string(forKey: DefaultsKeys.appLanguage) == nil)

        // First launch on an unsupported language falls back to English.
        let otherFirstLaunch = SettingsStore(
            userDefaults: defaults, notificationCenter: NotificationCenter(), preferredLanguages: ["ja-JP"]
        )
        #expect(otherFirstLaunch.appLanguage == .english)

        // Explicit in-app selection overrides system language and persists across relaunch in both directions.
        otherFirstLaunch.setAppLanguage(.vietnamese)
        #expect(otherFirstLaunch.appLanguage == .vietnamese)
        #expect(defaults.string(forKey: DefaultsKeys.appLanguage) == "vi")

        let relaunchedVietnamese = SettingsStore(
            userDefaults: defaults, notificationCenter: NotificationCenter(), preferredLanguages: ["en-US"]
        )
        #expect(relaunchedVietnamese.appLanguage == .vietnamese)

        relaunchedVietnamese.setAppLanguage(.english)
        #expect(defaults.string(forKey: DefaultsKeys.appLanguage) == "en")

        let relaunchedEnglish = SettingsStore(
            userDefaults: defaults, notificationCenter: NotificationCenter(), preferredLanguages: ["vi-VN"]
        )
        #expect(relaunchedEnglish.appLanguage == .english)
    }

    @Test func liveLanguageSwitchUpdatesLibraryReaderSettingsAndAIStudyUI() async throws {
        try await withRestoredLanguage {
            let suiteName = "learnbook-live-ui-\(UUID().uuidString)"
            let defaults = try #require(UserDefaults(suiteName: suiteName))
            defer { defaults.removePersistentDomain(forName: suiteName) }

            let store = SettingsStore(
                userDefaults: defaults,
                notificationCenter: NotificationCenter(),
                syncsAppLocalization: true,
                preferredLanguages: ["en-US"]
            )
            let aiSettingsVM = AISettingsViewModel(settingsStore: store, keyStore: InMemoryAPIKeyStore())

            assertEnglishUI(aiSettingsVM: aiSettingsVM)

            store.setAppLanguage(.vietnamese)
            assertVietnameseBaseline(aiSettingsVM: aiSettingsVM)

            store.setAppLanguage(.english)
            assertEnglishUI(aiSettingsVM: aiSettingsVM)
        }
    }

    @Test func liveLanguageSwitchUpdatesFoundationErrorsOnMainAndBackgroundThreads() async {
        await withRestoredLanguage {
            AppLocalization.shared.setLanguage(.vietnamese)
            #expect(EPUBError.drmProtected.userMessage == "Sách EPUB có bảo vệ DRM, không thể nhập")
            #expect(PDFError.passwordProtected.userMessage == "Tệp PDF có mật khẩu bảo vệ, không thể nhập")
            #expect(
                AnnotationStoreError.revisionMismatch.localizedDescription
                    == "Sách đã thay đổi phiên bản. Vui lòng mở lại sách từ Thư viện."
            )
            #expect(
                StudyLoopStoreError.corruptSidecar.localizedDescription
                    == "Tệp dữ liệu học tập đang bị lỗi. Ứng dụng không ghi đè để tránh mất dữ liệu."
            )
            #expect(
                AIProviderURLValidationError.publicHTTPRequiresHTTPS.localizedDescription
                    == "Máy chủ AI công cộng phải dùng HTTPS. HTTP chỉ dành cho địa chỉ nội bộ."
            )
            #expect(readAloudErrorMessage(VieNeuError.unauthorized) == "Không thể xác thực. Hãy kiểm tra API key.")

            AppLocalization.shared.setLanguage(.english)
            #expect(EPUBError.drmProtected.userMessage == "DRM-protected EPUB books cannot be imported")
            #expect(PDFError.passwordProtected.userMessage == "Password-protected PDF files cannot be imported")
            #expect(
                AnnotationStoreError.revisionMismatch.localizedDescription
                    == "The book revision changed. Please reopen the book from Library."
            )
            #expect(
                StudyLoopStoreError.corruptSidecar.localizedDescription
                    == "The study data file is corrupted. The app will not overwrite it to avoid data loss."
            )
            #expect(
                AIProviderURLValidationError.publicHTTPRequiresHTTPS.localizedDescription
                    == "Public AI servers must use HTTPS. HTTP is allowed for local addresses only."
            )
            #expect(readAloudErrorMessage(VieNeuError.unauthorized) ==
                "Authentication failed. Please check your API key.")

            let bgEnglish = await Task.detached { EPUBError.invalidArchive.userMessage }.value
            #expect(bgEnglish == "Invalid EPUB file; cannot import")

            AppLocalization.shared.setLanguage(.vietnamese)
            let bgVietnamese = await Task.detached { EPUBError.invalidArchive.userMessage }.value
            #expect(bgVietnamese == "Tệp EPUB không hợp lệ, không thể nhập")
        }
    }

    @Test func englishPluralAndSubstitutionFormsResolveAccurately() async {
        await withRestoredLanguage {
            AppLocalization.shared.setLanguage(.english)
            #expect(String(localized: "library.row.chapterCount", defaultValue: "\(1) chapters",
                           bundle: L10n.bundle, locale: L10n.locale) == "1 chapter")
            #expect(String(localized: "library.row.chapterCount", defaultValue: "\(5) chapters",
                           bundle: L10n.bundle, locale: L10n.locale) == "5 chapters")
            #expect(String(localized: "library.row.pageCount", defaultValue: "\(1) pages",
                           bundle: L10n.bundle, locale: L10n.locale) == "1 page")
            #expect(String(localized: "library.row.pageCount", defaultValue: "\(12) pages",
                           bundle: L10n.bundle, locale: L10n.locale) == "12 pages")
            #expect(String(localized: "conversations.badge.multiBooks", defaultValue: "\(1) books",
                           bundle: L10n.bundle, locale: L10n.locale) == "1 book")
            #expect(String(localized: "conversations.badge.multiBooks", defaultValue: "\(3) books",
                           bundle: L10n.bundle, locale: L10n.locale) == "3 books")
            #expect(String(localized: "search.resultCount", defaultValue: "\(1) results",
                           bundle: L10n.bundle, locale: L10n.locale) == "1 result")
            #expect(String(localized: "search.resultCount", defaultValue: "\(4) results",
                           bundle: L10n.bundle, locale: L10n.locale) == "4 results")
            #expect(String(localized: "search.scanningMatches", defaultValue: "\(1) results · \(2)/\(10)",
                           bundle: L10n.bundle, locale: L10n.locale) == "1 result · 2/10")
            #expect(String(localized: "search.scanningMatches", defaultValue: "\(3) results · \(2)/\(10)",
                           bundle: L10n.bundle, locale: L10n.locale) == "3 results · 2/10")
            #expect(String(localized: "search.interruptedSummary", defaultValue: "\(1) results (paused \(2)/\(10))",
                           bundle: L10n.bundle, locale: L10n.locale) == "1 result (paused 2/10)")
            #expect(String(localized: "search.interruptedSummary", defaultValue: "\(4) results (paused \(2)/\(10))",
                           bundle: L10n.bundle, locale: L10n.locale) == "4 results (paused 2/10)")
            #expect(String(localized: "settings.ai.modelCount", defaultValue: "\(1) models",
                           bundle: L10n.bundle, locale: L10n.locale) == "1 model")
            #expect(String(localized: "settings.ai.modelCount", defaultValue: "\(2) models",
                           bundle: L10n.bundle, locale: L10n.locale) == "2 models")
            #expect(String(localized: "studyLoop.proposal.stepCount", defaultValue: "\(1) steps",
                           bundle: L10n.bundle, locale: L10n.locale) == "1 step")
            #expect(String(localized: "studyLoop.proposal.stepCount", defaultValue: "\(3) steps",
                           bundle: L10n.bundle, locale: L10n.locale) == "3 steps")
        }
    }

    @Test func interpolationsPreserveArgumentsAcrossLanguages() async {
        await withRestoredLanguage {
            AppLocalization.shared.setLanguage(.english)
            #expect(
                String(localized: "settings.ai.testConnectionSuccess",
                       defaultValue: "Connection successful (\("gpt-4.1") • \(42) ms).",
                       bundle: L10n.bundle, locale: L10n.locale) == "Connection successful (gpt-4.1 • 42 ms)."
            )
            #expect(
                String(localized: "search.appendixTitle", defaultValue: "【Appendix】 \("Notes")",
                       bundle: L10n.bundle, locale: L10n.locale) == "【Appendix】 Notes"
            )

            AppLocalization.shared.setLanguage(.vietnamese)
            #expect(
                String(localized: "settings.ai.testConnectionSuccess",
                       defaultValue: "Connection successful (\("gpt-4.1") • \(42) ms).",
                       bundle: L10n.bundle, locale: L10n.locale) == "Kết nối thành công (gpt-4.1 • 42 ms)."
            )
            #expect(
                String(localized: "library.row.chapterCount", defaultValue: "\(5) chapters",
                       bundle: L10n.bundle, locale: L10n.locale) == "5 chương"
            )
            #expect(
                String(localized: "search.scanningMatches", defaultValue: "\(3) results · \(2)/\(10)",
                       bundle: L10n.bundle, locale: L10n.locale) == "3 kết quả · 2/10"
            )
        }
    }

    @Test func languageSwitchTriggersObservationTrackingForLiveSwiftUIUpdates() async {
        await withRestoredLanguage {
            AppLocalization.shared.setLanguage(.vietnamese)
            let invalidated = OSAllocatedUnfairLock(initialState: false)
            withObservationTracking {
                _ = LibraryFilter.all.title
            } onChange: {
                invalidated.withLock { $0 = true }
            }
            AppLocalization.shared.setLanguage(.english)
            #expect(invalidated.withLock { $0 })
        }
    }

    @Test func aiPromptDefaultsRemainUnchangedWhenUILanguageSwitches() async {
        await withRestoredLanguage {
            AppLocalization.shared.setLanguage(.vietnamese)
            let viPrompts = StudyPromptPresetID.allCases.map(\.defaultPrompt)
            let viPhases = GuidedStudyPhase.allCases.map(\.defaultPrompt)

            AppLocalization.shared.setLanguage(.english)
            let enPrompts = StudyPromptPresetID.allCases.map(\.defaultPrompt)
            let enPhases = GuidedStudyPhase.allCases.map(\.defaultPrompt)

            #expect(viPrompts == enPrompts)
            #expect(viPhases == enPhases)
        }
    }

    @Test func compiledEnglishAndVietnameseTablesHaveCompleteKeyParity() throws {
        let viBundle = AppLocalization.bundle(for: .vietnamese)
        let enBundle = AppLocalization.bundle(for: .english)

        let viURL = try #require(viBundle.url(forResource: "Localizable", withExtension: "strings"))
        let enStringsURL = try #require(enBundle.url(forResource: "Localizable", withExtension: "strings"))
        let enDictURL = try #require(enBundle.url(forResource: "Localizable", withExtension: "stringsdict"))

        let viStrings = try #require(NSDictionary(contentsOf: viURL) as? [String: String])
        let enStrings = try #require(NSDictionary(contentsOf: enStringsURL) as? [String: String])
        let enDict = try #require(NSDictionary(contentsOf: enDictURL) as? [String: Any])

        let enAllKeys = Set(enStrings.keys).union(enDict.keys)
        let missingInEnglish = Set(viStrings.keys).subtracting(enAllKeys).sorted()
        #expect(missingInEnglish.isEmpty)
    }

    @Test func syntheticEPUBSearchAndAnnotationExportSwitchCleanlyBetweenLanguages() async throws {
        try await withRestoredLanguage {
            let tempRoot = FileManager.default.temporaryDirectory
                .appendingPathComponent("learnbook-l10n-epub-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: tempRoot) }

            let epubURL = tempRoot.appendingPathComponent("sample.epub")
            try EPUBTestZIPBuilder.writeSimpleEPUB3(to: epubURL, title: "Sample Book", author: "Test Author")
            let repo = FileEPUBRepository(root: tempRoot.appendingPathComponent("epubs"))
            let staged = try repo.stageImport(from: epubURL)
            try repo.commitImport(staged)
            let book = staged.book
            let sampleAnnotation = BookAnnotation(
                id: UUID(), unitIndex: 0, utf16Start: 0, utf16Length: 5,
                witness: "Sample", quote: "Sample quote", note: "User note stays untranslated",
                createdAt: Date(), updatedAt: Date()
            )

            AppLocalization.shared.setLanguage(.english)
            let enMarkdown = AnnotationMarkdownExporter.export(
                bookTitle: "", format: .epub, annotations: [sampleAnnotation], unitTitleProvider: { _ in "" }
            )
            #expect(enMarkdown.contains("# Book"))
            #expect(enMarkdown.contains("## Chapter 1"))
            #expect(enMarkdown.contains("User note stays untranslated"))
            #expect(book.title == "Sample Book")

            AppLocalization.shared.setLanguage(.vietnamese)
            let viMarkdown = AnnotationMarkdownExporter.export(
                bookTitle: "", format: .epub, annotations: [sampleAnnotation], unitTitleProvider: { _ in "" }
            )
            #expect(viMarkdown.contains("# Sách"))
            #expect(viMarkdown.contains("## Chương 1"))
            #expect(viMarkdown.contains("User note stays untranslated"))
        }
    }
}
