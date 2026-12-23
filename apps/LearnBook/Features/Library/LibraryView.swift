import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @Bindable var router: Router
    @Environment(SettingsStore.self) private var settingsStore
    @State private var viewModel: LibraryViewModel
    @State private var showSettings = false

    init(router: Router, viewModel: LibraryViewModel? = nil) {
        self.router = router
        _viewModel = State(wrappedValue: viewModel ?? LibraryViewModel(
            epubRepository: router.epubRepository,
            pdfRepository: router.pdfRepository,
            epubProgressStore: router.epubProgressStore,
            toastCenter: router.toast
        ))
    }

    var body: some View {
        contentArea
            .background(DesignTokens.backgroundWhite)
            .navigationTitle(String(localized: "library.title", defaultValue: "Library",
                                    bundle: L10n.bundle, locale: L10n.locale))
            .searchable(
                text: $viewModel.searchText,
                prompt: String(localized: "library.search.placeholder", defaultValue: "Search by title or author",
                               bundle: L10n.bundle, locale: L10n.locale)
            )
        #if os(iOS)
            .toolbarTitleDisplayMode(.large)
        #endif
            .toolbar {
                if router.path.isEmpty {
                    ToolbarItem(placement: .automatic) {
                        Button {
                            showSettings = true
                        } label: {
                            Label(
                                String(localized: "settings.title", defaultValue: "AI Settings",
                                       bundle: L10n.bundle, locale: L10n.locale),
                                systemImage: "gearshape"
                            )
                            .labelStyle(.iconOnly)
                        }
                        .accessibilityLabel(String(localized: "settings.title", defaultValue: "AI Settings",
                                                   bundle: L10n.bundle, locale: L10n.locale))
                        .accessibilityIdentifier("librarySettingsButton")
                    }

                    PrimaryToolbarItem {
                        Button {
                            viewModel.presentEPUBImporter()
                        } label: {
                            Label(
                                String(localized: "library.import.bookAction", defaultValue: "Import Book",
                                       bundle: L10n.bundle, locale: L10n.locale),
                                systemImage: "plus"
                            )
                            .labelStyle(.iconOnly)
                        }
                        .disabled(viewModel.isImportBusy)
                        .accessibilityLabel(String(localized: "library.import.bookAction", defaultValue: "Import Book",
                                                   bundle: L10n.bundle, locale: L10n.locale))
                        .accessibilityIdentifier("importBookButton")
                    }
                }
            }
            .loadingOverlay(isLoading: viewModel.isLoading)
            .overlay {
                if viewModel.isBlockingEPUBOverlay {
                    LoadingView(
                        message: String(localized: "library.import.bookProgress", defaultValue: "Importing book...",
                                        bundle: L10n.bundle, locale: L10n.locale),
                        isBlocking: true
                    )
                }
            }
            .fileImporter(
                isPresented: $viewModel.isFileImporterPresented,
                allowedContentTypes: [.epub, .pdf],
                allowsMultipleSelection: false
            ) { result in
                if case let .success(urls) = result, let url = urls.first {
                    Task { await viewModel.importBook(from: url) }
                } else if case .failure = result {
                    router.toast.show(EPUBError.fileNotAccessible.userMessage, type: .error)
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView(settingsStore: settingsStore)
            }
            .sheet(isPresented: $viewModel.showEPUBInfo) {
                if let epub = viewModel.selectedEPUB {
                    EPUBInfoSheet(book: epub, coverURL: viewModel.coverURL(for: epub))
                }
            }
            .sheet(isPresented: $viewModel.showPDFInfo) {
                if let pdf = viewModel.selectedPDF {
                    PDFInfoSheet(book: pdf, coverURL: viewModel.coverURL(for: pdf))
                }
            }
            .alert(
                String(localized: "library.delete.title", defaultValue: "Delete Book?",
                       bundle: L10n.bundle, locale: L10n.locale),
                isPresented: Binding(
                    get: { viewModel.showDeleteEPUBConfirm != nil },
                    set: {
                        if !$0 {
                            viewModel.showDeleteEPUBConfirm = nil
                        }
                    }
                ),
                presenting: viewModel.showDeleteEPUBConfirm,
                actions: { epub in
                    Button(
                        String(localized: "common.delete", defaultValue: "Delete",
                               bundle: L10n.bundle, locale: L10n.locale),
                        role: .destructive
                    ) { Task { await viewModel.deleteEPUBConfirmed(epub) } }
                    Button(
                        String(localized: "common.cancel", defaultValue: "Cancel",
                               bundle: L10n.bundle, locale: L10n.locale),
                        role: .cancel
                    ) { viewModel.showDeleteEPUBConfirm = nil }
                },
                message: { epub in
                    Text(
                        String(
                            localized: "library.delete.message",
                            defaultValue: """
                            Are you sure you want to delete “\(epub.title)”? Highlights, notes, and study data \
                            for this book will be permanently deleted; previous AI conversations will be kept.
                            """,
                            bundle: L10n.bundle, locale: L10n.locale
                        )
                    )
                }
            )
            .alert(
                String(localized: "library.delete.title", defaultValue: "Delete Book?",
                       bundle: L10n.bundle, locale: L10n.locale),
                isPresented: Binding(
                    get: { viewModel.showDeletePDFConfirm != nil },
                    set: {
                        if !$0 {
                            viewModel.showDeletePDFConfirm = nil
                        }
                    }
                ),
                presenting: viewModel.showDeletePDFConfirm,
                actions: { pdf in
                    Button(
                        String(localized: "common.delete", defaultValue: "Delete",
                               bundle: L10n.bundle, locale: L10n.locale),
                        role: .destructive
                    ) { Task { await viewModel.deletePDFConfirmed(pdf) } }
                    Button(
                        String(localized: "common.cancel", defaultValue: "Cancel",
                               bundle: L10n.bundle, locale: L10n.locale),
                        role: .cancel
                    ) { viewModel.showDeletePDFConfirm = nil }
                },
                message: { pdf in
                    Text(
                        String(
                            localized: "library.delete.message",
                            defaultValue: """
                            Are you sure you want to delete “\(pdf.title)”? Highlights, notes, and study data \
                            for this book will be permanently deleted; previous AI conversations will be kept.
                            """,
                            bundle: L10n.bundle, locale: L10n.locale
                        )
                    )
                }
            )
            .alert(
                String(localized: "library.overwrite.title", defaultValue: "Overwrite Book?",
                       bundle: L10n.bundle, locale: L10n.locale),
                isPresented: $viewModel.isOverwriteAlertPresented,
                presenting: viewModel.pendingBookOverwrite,
                actions: { _ in
                    Button(
                        String(localized: "library.overwrite.confirm", defaultValue: "Overwrite",
                               bundle: L10n.bundle, locale: L10n.locale),
                        role: .destructive
                    ) { viewModel.confirmOverwriteEPUB() }
                    Button(
                        String(localized: "common.cancel", defaultValue: "Cancel",
                               bundle: L10n.bundle, locale: L10n.locale),
                        role: .cancel
                    ) { viewModel.cancelOverwriteEPUB() }
                },
                message: { pending in
                    Text(overwriteMessage(for: pending))
                }
            )
            .onChange(of: viewModel.isOverwriteAlertPresented) { _, isPresented in
                if !isPresented {
                    Task { @MainActor in
                        viewModel.cancelOverwriteEPUB()
                    }
                }
            }
            .task {
                await viewModel.load()
            }
    }
}

private extension LibraryView {
    @ViewBuilder
    var contentArea: some View {
        if !viewModel.hasAnyBook && !viewModel.isLoading {
            if viewModel.isCurrentFilterLoadFailed {
                ContentUnavailableView {
                    Label(
                        String(localized: "library.loadError.title", defaultValue: "Unable to Load Library",
                               bundle: L10n.bundle, locale: L10n.locale),
                        systemImage: "exclamationmark.triangle"
                    )
                } description: {
                    Text(
                        String(
                            localized: "library.loadError.description",
                            defaultValue: "An error occurred while reading the book list",
                            bundle: L10n.bundle, locale: L10n.locale
                        )
                    )
                } actions: {
                    Button(String(
                        localized: "common.retry", defaultValue: "Retry",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) {
                        Task { await viewModel.load(force: true) }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(DesignTokens.accent)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("library.loadError")
            } else {
                ContentUnavailableView {
                    Label(
                        String(localized: "library.empty.title", defaultValue: "No Books Yet",
                               bundle: L10n.bundle, locale: L10n.locale),
                        systemImage: "books.vertical"
                    )
                } description: {
                    Text(
                        String(
                            localized: "library.empty.booksDescription",
                            defaultValue: "Tap + to import an EPUB or PDF file from your device",
                            bundle: L10n.bundle, locale: L10n.locale
                        )
                    )
                } actions: {
                    Button(String(
                        localized: "library.import.bookAction", defaultValue: "Import Book",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) {
                        viewModel.presentEPUBImporter()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(DesignTokens.accent)
                    Button(String(
                        localized: "common.refresh", defaultValue: "Refresh",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) {
                        Task { await viewModel.load(force: true) }
                    }
                    .buttonStyle(.bordered)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("library.empty")
            }
        } else {
            VStack(spacing: 0) {
                if viewModel.showFormatFilter {
                    Picker(
                        String(localized: "library.filter.label", defaultValue: "Format",
                               bundle: L10n.bundle, locale: L10n.locale),
                        selection: $viewModel.filter
                    ) {
                        ForEach(LibraryFilter.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, DesignTokens.spacing16)
                    .padding(.vertical, DesignTokens.spacing8)
                    .accessibilityIdentifier("libraryFormatFilter")
                }

                if viewModel.filteredItems.isEmpty, viewModel.isSearchActive {
                    ContentUnavailableView.search(text: viewModel.searchText)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        Section {
                            ForEach(viewModel.filteredItems) { item in
                                // swiftlint:disable switch_case_alignment
                                switch item {
                                    case let .epub(epub):
                                        epubRow(epub)
                                    case let .pdf(pdf):
                                        pdfRow(pdf)
                                }
                                // swiftlint:enable switch_case_alignment
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .background(DesignTokens.backgroundWhite)
                    .disabled(viewModel.isImportBusy)
                    .refreshable {
                        await viewModel.load(force: true)
                    }
                }
            }
        }
    }

    func epubRow(_ epub: EPUBBook) -> some View {
        BookRowButton(accessory: .open) {
            guard !viewModel.isImportBusy else { return }
            router.push(.epubReading(bookId: epub.id))
        } label: {
            VStack(alignment: .leading, spacing: DesignTokens.spacing4) {
                HStack(spacing: DesignTokens.spacing8) {
                    Text(epub.title)
                        .font(DesignTokens.Typography.subheadline.weight(.semibold))
                        .foregroundStyle(DesignTokens.text)
                        .lineLimit(2)
                    formatBadge("EPUB")
                }
                HStack(spacing: DesignTokens.spacing8) {
                    if let author = epub.author, !author.isEmpty {
                        Text(author)
                            .font(DesignTokens.Typography.footnote)
                            .foregroundStyle(DesignTokens.muted)
                            .lineLimit(1)
                    }
                    Text(
                        String(localized: "library.row.chapterCount", defaultValue: "\(epub.chapterCount) chapters",
                               bundle: L10n.bundle, locale: L10n.locale)
                    )
                    .font(DesignTokens.Typography.footnote)
                    .foregroundStyle(DesignTokens.muted)
                }
            }
        }
        #if os(iOS)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                viewModel.confirmDeleteEPUB(epub)
            } label: {
                Label(String(localized: "common.delete", defaultValue: "Delete",
                             bundle: L10n.bundle, locale: L10n.locale), systemImage: "trash")
            }
            .tint(DesignTokens.error)
            Button {
                viewModel.openEPUBInfo(epub)
            } label: {
                Label(String(localized: "common.info", defaultValue: "Info",
                             bundle: L10n.bundle, locale: L10n.locale), systemImage: "info.circle")
            }
            .tint(DesignTokens.accent)
        }
        #else
        .contextMenu { epubContextMenu(epub) }
        #endif
        .accessibilityIdentifier("library.row.epub.\(epub.id)")
    }

    func pdfRow(_ pdf: PDFBook) -> some View {
        BookRowButton(accessory: .open) {
            guard !viewModel.isImportBusy else { return }
            router.push(.pdfReading(bookId: pdf.id))
        } label: {
            VStack(alignment: .leading, spacing: DesignTokens.spacing4) {
                HStack(spacing: DesignTokens.spacing8) {
                    Text(pdf.title)
                        .font(DesignTokens.Typography.subheadline.weight(.semibold))
                        .foregroundStyle(DesignTokens.text)
                        .lineLimit(2)
                    formatBadge("PDF")
                }
                HStack(spacing: DesignTokens.spacing8) {
                    if let author = pdf.author, !author.isEmpty {
                        Text(author)
                            .font(DesignTokens.Typography.footnote)
                            .foregroundStyle(DesignTokens.muted)
                            .lineLimit(1)
                    }
                    Text(
                        String(localized: "library.row.pageCount", defaultValue: "\(pdf.pageCount) pages",
                               bundle: L10n.bundle, locale: L10n.locale)
                    )
                    .font(DesignTokens.Typography.footnote)
                    .foregroundStyle(DesignTokens.muted)
                }
            }
        }
        #if os(iOS)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                viewModel.confirmDeletePDF(pdf)
            } label: {
                Label(String(localized: "common.delete", defaultValue: "Delete",
                             bundle: L10n.bundle, locale: L10n.locale), systemImage: "trash")
            }
            .tint(DesignTokens.error)
            Button {
                viewModel.openPDFInfo(pdf)
            } label: {
                Label(String(localized: "common.info", defaultValue: "Info",
                             bundle: L10n.bundle, locale: L10n.locale), systemImage: "info.circle")
            }
            .tint(DesignTokens.accent)
        }
        #else
        .contextMenu { pdfContextMenu(pdf) }
        #endif
        .accessibilityIdentifier("library.row.pdf.\(pdf.id)")
    }

    #if os(macOS)
    @ViewBuilder
    func epubContextMenu(_ epub: EPUBBook) -> some View {
        Button(String(
            localized: "common.info", defaultValue: "Info",
            bundle: L10n.bundle, locale: L10n.locale
        ), systemImage: "info.circle") {
            viewModel.openEPUBInfo(epub)
        }
        Button(
            String(localized: "common.delete", defaultValue: "Delete", bundle: L10n.bundle, locale: L10n.locale),
            systemImage: "trash",
            role: .destructive
        ) {
            viewModel.confirmDeleteEPUB(epub)
        }
    }

    @ViewBuilder
    func pdfContextMenu(_ pdf: PDFBook) -> some View {
        Button(String(
            localized: "common.info", defaultValue: "Info",
            bundle: L10n.bundle, locale: L10n.locale
        ), systemImage: "info.circle") {
            viewModel.openPDFInfo(pdf)
        }
        Button(
            String(localized: "common.delete", defaultValue: "Delete", bundle: L10n.bundle, locale: L10n.locale),
            systemImage: "trash",
            role: .destructive
        ) {
            viewModel.confirmDeletePDF(pdf)
        }
    }
    #endif

    func formatBadge(_ label: String) -> some View {
        Text(label)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(DesignTokens.accent)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(DesignTokens.accent.opacity(0.12), in: Capsule())
    }

    func overwriteMessage(for pending: PendingOverwriteImport) -> String {
        pending.confirmationMessage
    }
}
