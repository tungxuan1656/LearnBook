import Foundation

enum ReadingTheme: String, Codable, CaseIterable, Equatable, Identifiable {
    case sach
    case xanhDiu
    case xanhLam
    case dem
    case amoled

    var id: String {
        rawValue
    }

    var title: String {
        // swiftlint:disable switch_case_alignment
        switch self {
            case .sach:
                return String(localized: "theme.sach", defaultValue: "Book", bundle: L10n.bundle, locale: L10n.locale)
            case .xanhDiu:
                return String(localized: "theme.xanhDiu", defaultValue: "Sage",
                              bundle: L10n.bundle, locale: L10n.locale)
            case .xanhLam:
                return String(localized: "theme.xanhLam", defaultValue: "Blue",
                              bundle: L10n.bundle, locale: L10n.locale)
            case .dem:
                return String(localized: "theme.dem", defaultValue: "Night", bundle: L10n.bundle, locale: L10n.locale)
            case .amoled:
                return String(localized: "theme.amoled", defaultValue: "AMOLED",
                              bundle: L10n.bundle, locale: L10n.locale)
        }
        // swiftlint:enable switch_case_alignment
    }
}
