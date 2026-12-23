import Foundation

nonisolated struct AnnotationLocator: Equatable, Hashable, Sendable {
    let unitIndex: Int
    let utf16Start: Int
    let utf16Length: Int
    let witness: String
    let quote: String

    var utf16End: Int {
        utf16Start + utf16Length
    }
}

nonisolated struct BookAnnotation: Codable, Equatable, Hashable, Identifiable, Sendable {
    let id: UUID
    let unitIndex: Int
    let utf16Start: Int
    let utf16Length: Int
    let witness: String
    let quote: String
    var note: String?
    let createdAt: Date
    var updatedAt: Date

    var utf16End: Int {
        utf16Start + utf16Length
    }

    var trimmedNote: String? {
        guard let note else { return nil }
        let cleaned = note.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }
}

nonisolated struct BookAnnotationFile: Codable, Equatable, Sendable {
    static let currentVersion = 1

    let version: Int
    let importId: UUID
    var items: [BookAnnotation]
}

nonisolated enum HighlightUpsertResult: Equatable, Sendable {
    case created(BookAnnotation, all: [BookAnnotation])
    case existing(BookAnnotation, all: [BookAnnotation])
}

nonisolated enum AnnotationStoreError: Error, LocalizedError, Equatable {
    case invalidSlug
    case bookNotFound
    case revisionMismatch
    case corruptSidecar
    case unsupportedVersion
    case invalidLocator
    case overlappingHighlight
    case annotationNotFound
    case writeFailed

    var errorDescription: String? {
        // swiftlint:disable switch_case_alignment
        switch self {
            case .invalidSlug, .bookNotFound:
                return String(
                    localized: "annotations.error.bookNotFound", defaultValue: "Book not found on this device.",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .revisionMismatch:
                return String(
                    localized: "annotations.error.revisionMismatch",
                    defaultValue: "The book revision changed. Please reopen the book from Library.",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .corruptSidecar, .unsupportedVersion:
                return String(
                    localized: "annotations.error.corruptSidecar",
                    defaultValue: """
                    The annotations file is corrupted or incompatible. Existing data has been preserved.
                    """,
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .invalidLocator:
                return String(
                    localized: "annotations.error.invalidLocator",
                    defaultValue: "Unable to locate the selected passage.",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .overlappingHighlight:
                return String(
                    localized: "annotations.error.overlapping",
                    defaultValue: "This passage overlaps an existing highlight.",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .annotationNotFound:
                return String(localized: "annotations.error.notFound", defaultValue: "This highlight no longer exists.",
                              bundle: L10n.bundle, locale: L10n.locale)
            case .writeFailed:
                return String(
                    localized: "annotations.error.writeFailed",
                    defaultValue: "Unable to save annotation. Please try again.",
                    bundle: L10n.bundle, locale: L10n.locale
                )
        }
        // swiftlint:enable switch_case_alignment
    }
}

nonisolated enum AnnotationMarkdownExporter {
    static func export(
        bookTitle: String,
        format: BookFormat,
        annotations: [BookAnnotation],
        unitTitleProvider: (Int) -> String
    ) -> String {
        let sorted = annotations.sorted {
            if $0.unitIndex != $1.unitIndex {
                return $0.unitIndex < $1.unitIndex
            }
            return $0.utf16Start < $1.utf16Start
        }
        let defaultBookTitle = String(localized: "annotations.export.defaultBookTitle", defaultValue: "Book",
                                      bundle: L10n.bundle, locale: L10n.locale)
        var lines = ["# \(bookTitle.isEmpty ? defaultBookTitle : bookTitle)"]
        var lastUnit: Int?
        for item in sorted {
            if lastUnit != item.unitIndex {
                lastUnit = item.unitIndex
                let unitTitle = unitTitleProvider(item.unitIndex).trimmingCharacters(in: .whitespacesAndNewlines)
                let fallback = format == .pdf
                    ? String(localized: "pdf.pageNumber", defaultValue: "Page \(item.unitIndex + 1)",
                             bundle: L10n.bundle, locale: L10n.locale)
                    : String(localized: "reader.chapterNumber", defaultValue: "Chapter \(item.unitIndex + 1)",
                             bundle: L10n.bundle, locale: L10n.locale)
                lines.append("")
                lines.append("## \(unitTitle.isEmpty ? fallback : unitTitle)")
            }
            lines.append("")
            let quotedLines = item.quote
                .split(separator: "\n", omittingEmptySubsequences: false)
                .map { "> \($0)" }
                .joined(separator: "\n")
            lines.append(quotedLines)
            if let note = item.trimmedNote {
                lines.append("")
                lines.append(note)
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }
}
