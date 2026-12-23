import Foundation

nonisolated enum EPUBError: Error, Equatable, Sendable {
    case fileNotAccessible
    case invalidArchive
    case archiveTooLarge
    case unsafePath
    case drmProtected
    case missingOPF
    case malformedOPF
    case emptySpine
    case invalidSlug
    case saveFailed
    case destinationChanged
    case bookNotFound(slug: String)

    var userMessage: String {
        // swiftlint:disable switch_case_alignment
        switch self {
            case .fileNotAccessible:
                return String(
                    localized: "epub.error.fileNotAccessible",
                    defaultValue: "Unable to read the selected EPUB file",
                    bundle: L10n.bundle,
                    locale: L10n.locale
                )
            case .invalidArchive:
                return String(
                    localized: "epub.error.invalidArchive", defaultValue: "Invalid EPUB file; cannot import",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .archiveTooLarge:
                return String(
                    localized: "epub.error.archiveTooLarge",
                    defaultValue: "EPUB file exceeds the size limit (100 MB)",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .unsafePath:
                return String(localized: "epub.error.unsafePath", defaultValue: "EPUB file contains an invalid path",
                              bundle: L10n.bundle, locale: L10n.locale)
            case .drmProtected:
                return String(
                    localized: "epub.error.drmProtected", defaultValue: "DRM-protected EPUB books cannot be imported",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .missingOPF, .malformedOPF:
                return String(
                    localized: "epub.error.malformedOPF", defaultValue: "Malformed EPUB structure; cannot import",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .emptySpine:
                return String(
                    localized: "epub.error.emptySpine",
                    defaultValue: "EPUB file contains no readable content",
                    bundle: L10n.bundle,
                    locale: L10n.locale
                )
            case .invalidSlug, .saveFailed:
                return String(localized: "epub.error.saveFailed", defaultValue: "Unable to save EPUB book",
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
            case .invalidArchive: return "invalidArchive"
            case .archiveTooLarge: return "archiveTooLarge"
            case .unsafePath: return "unsafePath"
            case .drmProtected: return "drmProtected"
            case .missingOPF: return "missingOPF"
            case .malformedOPF: return "malformedOPF"
            case .emptySpine: return "emptySpine"
            case .invalidSlug: return "invalidSlug"
            case .saveFailed: return "saveFailed"
            case .destinationChanged: return "destinationChanged"
            case .bookNotFound: return "bookNotFound"
        }
        // swiftlint:enable switch_case_alignment
    }
}
