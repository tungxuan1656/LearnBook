import Foundation

nonisolated enum BookFormat: String, Codable, Hashable, Sendable {
    case epub
    case pdf

    func bookKey(slug: String) -> String {
        "\(rawValue):\(slug)"
    }
}

nonisolated struct PDFBook: Codable, Equatable, Sendable, Identifiable {
    let id: String
    let importId: UUID
    let title: String
    let author: String?
    let pageCount: Int
    let coverFileName: String?
    let outline: [PDFOutlineItem]
    let importedAt: Date

    var bookKey: String {
        BookFormat.pdf.bookKey(slug: id)
    }
}

nonisolated struct PDFOutlineItem: Codable, Equatable, Sendable, Identifiable {
    let id: String
    let title: String
    let pageIndex: Int?
    let children: [PDFOutlineItem]

    func displayTitle(siblingIndex: Int) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return trimmed
        }
        if let pageIndex {
            return String(localized: "pdf.pageNumber", defaultValue: "Page \(pageIndex + 1)",
                          bundle: L10n.bundle, locale: L10n.locale)
        }
        return String(localized: "pdf.sectionNumber", defaultValue: "Section \(siblingIndex + 1)",
                      bundle: L10n.bundle, locale: L10n.locale)
    }
}

nonisolated struct PDFReadingPosition: Codable, Equatable, Sendable {
    var bookId: String
    var importId: UUID
    var pageIndex: Int
    var verticalOffset: Double
    var updatedAt: Date
    var bookImportedAt: Double?
}
