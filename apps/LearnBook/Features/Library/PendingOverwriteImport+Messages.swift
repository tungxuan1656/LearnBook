import Foundation

enum PendingOverwriteImport: Equatable {
    case epub(StagedEPUBImport)
    case pdf(StagedPDFImport)

    var stagingDirectory: URL {
        // swiftlint:disable switch_case_alignment
        switch self {
            case let .epub(staged): return staged.stagingDirectory
            case let .pdf(staged): return staged.stagingDirectory
        }
        // swiftlint:enable switch_case_alignment
    }

    var format: BookFormat {
        // swiftlint:disable switch_case_alignment
        switch self {
            case .epub: return .epub
            case .pdf: return .pdf
        }
        // swiftlint:enable switch_case_alignment
    }
}

extension PendingOverwriteImport {
    var confirmationMessage: String {
        // swiftlint:disable switch_case_alignment
        switch self {
            case let .epub(staged):
                switch staged.existingDestination {
                    case let .valid(existing):
                        Self.validMessage(title: existing.title, isPDF: false)
                    case .corrupt:
                        Self.corruptMessage(title: staged.book.title)
                    case .none:
                        Self.genericMessage()
                }
            case let .pdf(staged):
                switch staged.existingDestination {
                    case let .valid(existing):
                        Self.validMessage(title: existing.title, isPDF: true)
                    case .corrupt:
                        Self.corruptMessage(title: staged.book.title)
                    case .none:
                        Self.genericMessage()
                }
        }
        // swiftlint:enable switch_case_alignment
    }

    private static func validMessage(title: String, isPDF: Bool) -> String {
        if isPDF {
            return String(
                localized: "library.overwrite.pdfValid",
                defaultValue: """
                “\(title)” is already in your library. Overwriting will permanently delete reading progress, \
                highlights, notes, and study data from the previous revision. Continue?
                """,
                bundle: L10n.bundle, locale: L10n.locale
            )
        }
        return String(
            localized: "library.overwrite.valid",
            defaultValue: """
            “\(title)” is already in your library. Overwriting will permanently delete reading progress, \
            highlights, notes, and study data from the previous revision. Continue?
            """,
            bundle: L10n.bundle, locale: L10n.locale
        )
    }

    private static func corruptMessage(title: String) -> String {
        String(
            localized: "library.overwrite.corrupt",
            defaultValue: """
            A book folder for “\(title)” already exists but its data is corrupted. Overwriting will \
            permanently delete the old data, highlights, notes, and study data. Continue?
            """,
            bundle: L10n.bundle, locale: L10n.locale
        )
    }

    private static func genericMessage() -> String {
        String(
            localized: "library.overwrite.generic",
            defaultValue: """
            Do you want to overwrite this book? Highlights, notes, and study data from the previous revision \
            will be permanently deleted.
            """,
            bundle: L10n.bundle, locale: L10n.locale
        )
    }
}
