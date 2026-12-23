// swiftlint:disable trailing_comma
import Foundation
@testable import LearnBook
import Testing

@Suite(.serialized)
@MainActor
struct TOCLocalizationTests {
    private func withRestoredLanguage(_ body: () async throws -> Void) async rethrows {
        let previous = AppLocalization.shared.language
        defer { AppLocalization.shared.setLanguage(previous) }
        try await body()
    }

    @Test func unnamedEPUB3AndEPUB2TOCEntriesSwitchLanguageAfterImportWithoutAlteringBookTitles() async throws {
        try await withRestoredLanguage {
            let tempRoot = FileManager.default.temporaryDirectory
                .appendingPathComponent("learnbook-l10n-toc-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: tempRoot) }

            let repo = FileEPUBRepository(root: tempRoot.appendingPathComponent("epubs"))

            // Import BOTH EPUB 3 (<nav>) and EPUB 2 (toc.ncx) while UI language is Vietnamese.
            AppLocalization.shared.setLanguage(.vietnamese)
            let epub3URL = tempRoot.appendingPathComponent("unnamed-toc-v3.epub")
            try Self.writeEPUB3WithUnnamedTOCGroup(to: epub3URL)
            let staged3 = try repo.stageImport(from: epub3URL)
            try repo.commitImport(staged3)

            let epub2URL = tempRoot.appendingPathComponent("unnamed-toc-v2.epub")
            try Self.writeEPUB2WithUnnamedTOCGroup(to: epub2URL)
            let staged2 = try repo.stageImport(from: epub2URL)
            try repo.commitImport(staged2)

            let loaded3 = try #require(try repo.book(slug: staged3.book.id))
            let loaded2 = try #require(try repo.book(slug: staged2.book.id))

            // Persisted metadata keeps raw empty title for unnamed groups and literal book titles intact.
            #expect(loaded3.toc.first?.title == "")
            #expect(loaded3.toc.dropFirst().first?.title == "Mục 1")
            #expect(loaded2.toc.first?.title == "")

            // In Vietnamese, unnamed groups render as "Mục 1".
            #expect(EPUBContentsView.flattenedEntries(for: loaded3).map(\.title) == [
                "Mục 1",
                "Vì sao Mặt Trăng đổi hình?",
                "Mục 1",
            ])
            #expect(EPUBContentsView.flattenedEntries(for: loaded2).map(\.title) == [
                "Mục 1",
                "Chương mở đầu",
            ])

            // Switch to English AFTER import without re-importing.
            AppLocalization.shared.setLanguage(.english)
            #expect(EPUBContentsView.flattenedEntries(for: loaded3).map(\.title) == [
                "Section 1",
                "Vì sao Mặt Trăng đổi hình?",
                "Mục 1",
            ])
            #expect(EPUBContentsView.flattenedEntries(for: loaded2).map(\.title) == [
                "Section 1",
                "Chương mở đầu",
            ])

            var toolOutline: [[String: Any]] = []
            BookToolService.flattenEPUBTOC(loaded3.toc, depth: 0, maxAllowedUnit: 5, limit: 10, out: &toolOutline)
            #expect(toolOutline.first?["title"] as? String == "Section 1")
            #expect(toolOutline.last?["title"] as? String == "Mục 1")

            // Legacy cached metadata with a previously saved non-empty title is never guessed as fallback.
            let legacyItem = EPUBTOCItem(
                id: "legacy-1", title: "Mục 1", href: nil, fragment: nil, spineIndex: nil, children: []
            )
            #expect(legacyItem.displayTitle(siblingIndex: 0) == "Mục 1")
        }
    }

    @Test func unnamedPDFOutlineEntriesSwitchLanguageAtDisplayTime() async {
        await withRestoredLanguage {
            let book = PDFBook(
                id: "pdf-outline-l10n",
                importId: UUID(),
                title: "Outline Sample",
                author: nil,
                pageCount: 2,
                coverFileName: nil,
                outline: [
                    PDFOutlineItem(
                        id: "0",
                        title: "",
                        pageIndex: nil,
                        children: [
                            PDFOutlineItem(id: "0-0", title: "", pageIndex: 0, children: []),
                            PDFOutlineItem(id: "0-1", title: "Mục 1", pageIndex: 1, children: []),
                        ]
                    ),
                ],
                importedAt: Date()
            )

            AppLocalization.shared.setLanguage(.vietnamese)
            #expect(PDFOutlineView.flattenedEntries(for: book).map(\.title) == ["Mục 1", "Trang 1", "Mục 1"])

            AppLocalization.shared.setLanguage(.english)
            #expect(PDFOutlineView.flattenedEntries(for: book).map(\.title) == ["Section 1", "Page 1", "Mục 1"])
        }
    }

    private static func writeEPUB3WithUnnamedTOCGroup(to url: URL) throws {
        let containerXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
          <rootfiles>
            <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
          </rootfiles>
        </container>
        """
        let opfXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="pub-id">
          <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
            <dc:title>Unnamed EPUB3 TOC</dc:title>
            <dc:language>vi</dc:language>
          </metadata>
          <manifest>
            <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
            <item id="ch1" href="ch1.xhtml" media-type="application/xhtml+xml"/>
            <item id="ch2" href="ch2.xhtml" media-type="application/xhtml+xml"/>
          </manifest>
          <spine>
            <itemref idref="ch1"/>
            <itemref idref="ch2"/>
          </spine>
        </package>
        """
        let navHTML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">
          <body>
            <nav epub:type="toc">
              <ol>
                <li><span></span><ol><li><a href="ch1.xhtml">Vì sao Mặt Trăng đổi hình?</a></li></ol></li>
                <li><a href="ch2.xhtml">Mục 1</a></li>
              </ol>
            </nav>
          </body>
        </html>
        """
        let ch1 = "<html><body><h1>Ch1</h1><p>Body 1</p></body></html>"
        let ch2 = "<html><body><h1>Ch2</h1><p>Body 2</p></body></html>"
        try EPUBTestZIPBuilder.writeZIP(entries: [
            .init(name: "mimetype", data: Data("application/epub+zip".utf8)),
            .init(name: "META-INF/container.xml", data: Data(containerXML.utf8)),
            .init(name: "OEBPS/content.opf", data: Data(opfXML.utf8)),
            .init(name: "OEBPS/nav.xhtml", data: Data(navHTML.utf8)),
            .init(name: "OEBPS/ch1.xhtml", data: Data(ch1.utf8)),
            .init(name: "OEBPS/ch2.xhtml", data: Data(ch2.utf8)),
        ], to: url)
    }

    private static func writeEPUB2WithUnnamedTOCGroup(to url: URL) throws {
        let containerXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
          <rootfiles>
            <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
          </rootfiles>
        </container>
        """
        let opfXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <package xmlns="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="pub-id">
          <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
            <dc:title>Unnamed EPUB2 TOC</dc:title>
            <dc:language>vi</dc:language>
          </metadata>
          <manifest>
            <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
            <item id="ch1" href="ch1.xhtml" media-type="application/xhtml+xml"/>
          </manifest>
          <spine toc="ncx">
            <itemref idref="ch1"/>
          </spine>
        </package>
        """
        let ncxXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">
          <navMap>
            <navPoint id="np-1" playOrder="1">
              <navLabel><text></text></navLabel>
              <navPoint id="np-2" playOrder="2">
                <navLabel><text>Chương mở đầu</text></navLabel>
                <content src="ch1.xhtml"/>
              </navPoint>
            </navPoint>
          </navMap>
        </ncx>
        """
        let ch1 = "<html><body><h1>Ch1</h1><p>Body 1</p></body></html>"
        try EPUBTestZIPBuilder.writeZIP(entries: [
            .init(name: "mimetype", data: Data("application/epub+zip".utf8)),
            .init(name: "META-INF/container.xml", data: Data(containerXML.utf8)),
            .init(name: "OEBPS/content.opf", data: Data(opfXML.utf8)),
            .init(name: "OEBPS/toc.ncx", data: Data(ncxXML.utf8)),
            .init(name: "OEBPS/ch1.xhtml", data: Data(ch1.utf8)),
        ], to: url)
    }
}

// swiftlint:enable trailing_comma
