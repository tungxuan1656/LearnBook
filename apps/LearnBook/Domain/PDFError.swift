import Foundation

nonisolated enum PDFError: Error, Equatable, Sendable {
    case fileNotAccessible
    case invalidPDF
    case fileTooLarge
    case passwordProtected
    case emptyDocument
    case invalidSlug
    case saveFailed
    case destinationChanged
    case bookNotFound(slug: String)

    var userMessage: String {
        // swiftlint:disable switch_case_alignment
        switch self {
            case .fileNotAccessible:
                return String(
                    localized: "pdf.error.fileNotAccessible",
                    defaultValue: "Unable to read the selected PDF file",
                    bundle: L10n.bundle,
                    locale: L10n.locale
                )
            case .invalidPDF:
                return String(localized: "pdf.error.invalidPDF", defaultValue: "Invalid PDF file; cannot import",
                              bundle: L10n.bundle, locale: L10n.locale)
            case .fileTooLarge:
                return String(
                    localized: "pdf.error.fileTooLarge", defaultValue: "PDF file exceeds the size limit (200 MB)",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .passwordProtected:
                return String(
                    localized: "pdf.error.passwordProtected",
                    defaultValue: "Password-protected PDF files cannot be imported",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .emptyDocument:
                return String(localized: "pdf.error.emptyDocument", defaultValue: "PDF file contains no readable pages",
                              bundle: L10n.bundle, locale: L10n.locale)
            case .invalidSlug, .saveFailed:
                return String(localized: "pdf.error.saveFailed", defaultValue: "Unable to save PDF book",
                              bundle: L10n.bundle, locale: L10n.locale)
            case .destinationChanged:
                return String(
                    localized: "epub.error.destinationChanged",
                    defaultValue: "Library changed during import. Please try again",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .bookNotFound:
                return String(localized: "common.bookNotFound", defaultValue: "Book not found",
                              bundle: L10n.bundle, locale: L10n.locale)
        }
        // swiftlint:enable switch_case_alignment
    }

    var diagnosticCode: String {
        // swiftlint:disable switch_case_alignment
        switch self {
            case .fileNotAccessible: return "fileNotAccessible"
            case .invalidPDF: return "invalidPDF"
            case .fileTooLarge: return "fileTooLarge"
            case .passwordProtected: return "passwordProtected"
            case .emptyDocument: return "emptyDocument"
            case .invalidSlug: return "invalidSlug"
            case .saveFailed: return "saveFailed"
            case .destinationChanged: return "destinationChanged"
            case .bookNotFound: return "bookNotFound"
        }
        // swiftlint:enable switch_case_alignment
    }
}
