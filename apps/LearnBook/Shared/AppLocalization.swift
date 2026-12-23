import Foundation
import Observation
import os

nonisolated enum AppLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case english = "en"
    case vietnamese = "vi"

    static let defaultLanguage: AppLanguage = .english

    /// Resolves the initial language on first launch from the system's preferred languages,
    /// matching Vietnamese (`vi`) or English (`en`) in priority order and falling back to English (`en`).
    static func systemDefault(preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        for identifier in preferredLanguages {
            let code = Locale(identifier: identifier).language.languageCode?.identifier.lowercased()
                ?? identifier.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init)?.lowercased()
            if code == AppLanguage.vietnamese.rawValue {
                return .vietnamese
            }
            if code == AppLanguage.english.rawValue {
                return .english
            }
        }
        return defaultLanguage
    }

    var id: String {
        rawValue
    }

    /// Native autonym so users can always identify their language regardless of the active UI language.
    var nativeDisplayName: String {
        // swiftlint:disable switch_case_alignment
        switch self {
            case .english: "English"
            case .vietnamese: "Tiếng Việt"
        }
        // swiftlint:enable switch_case_alignment
    }

    var locale: Locale {
        Locale(identifier: rawValue)
    }
}

@MainActor
@Observable
final class AppLocalization {
    static let shared = AppLocalization()

    private nonisolated static let lockedLanguage = OSAllocatedUnfairLock(initialState: AppLanguage.systemDefault())
    private nonisolated static let cachedBundles: [AppLanguage: Bundle] = {
        var result: [AppLanguage: Bundle] = [:]
        for language in AppLanguage.allCases {
            if let url = Bundle.main.url(forResource: language.rawValue, withExtension: "lproj"),
               let bundle = Bundle(url: url)
            { // swiftlint:disable:this opening_brace
                result[language] = bundle
            }
        }
        return result
    }()

    private(set) var language: AppLanguage

    private init() {
        language = Self.lockedLanguage.withLock { $0 }
    }

    func setLanguage(_ newLanguage: AppLanguage) {
        Self.lockedLanguage.withLock { $0 = newLanguage }
        if language != newLanguage {
            language = newLanguage
        }
    }

    /// Thread-safe active language snapshot. When read on the main thread (such as inside SwiftUI view bodies),
    /// touches the `@Observable` `language` property so SwiftUI automatically invalidates and re-renders views.
    nonisolated static var currentLanguage: AppLanguage {
        if Thread.isMainThread {
            return MainActor.assumeIsolated { shared.language }
        }
        return lockedLanguage.withLock { $0 }
    }

    nonisolated static var locale: Locale {
        currentLanguage.locale
    }

    nonisolated static var bundle: Bundle {
        bundle(for: currentLanguage)
    }

    nonisolated static func bundle(for language: AppLanguage) -> Bundle {
        cachedBundles[language] ?? .main
    }
}

/// Short namespace for passing the active in-app bundle and locale to localized strings
/// and Foundation formatters without breaking Xcode String Catalog extraction.
nonisolated enum L10n {
    static var locale: Locale {
        AppLocalization.locale
    }

    static var bundle: Bundle {
        AppLocalization.bundle
    }
}
