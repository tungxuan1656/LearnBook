import SwiftUI

extension EPUBReaderView {
    func headerBar(width: CGFloat) -> some View {
        #if os(iOS)
        let usesOverflow = width < 370
        #else
        let usesOverflow = width < 290
        #endif
        return VStack(spacing: 0) {
            HStack {
                Text("【\(viewModel.displayChapterCounter)】 \(viewModel.currentChapterTitle)")
                    .font(DesignTokens.Typography.caption2)
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1)
                    .accessibilityIdentifier("epubChapterText")
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
            .background(theme.headerBackground)

            HStack(spacing: ReaderHeaderLayout.spacing) {
                ReaderIconButton(symbol: "chevron.left", theme: theme, iconSize: 13) {
                    exitReader()
                }
                .keyboardShortcut(isActive ? KeyboardShortcut("[") : nil)
                .accessibilityIdentifier("epubBackButton")
                .accessibilityLabel(String(localized: "reader.backToLibrary", defaultValue: "Back to Library",
                                           bundle: L10n.bundle, locale: L10n.locale))

                Spacer(minLength: 0)

                headerActions(usesOverflow: usesOverflow)
            }
            .padding(.horizontal, ReaderHeaderLayout.sidePadding)
        }
    }

    private func headerActions(usesOverflow: Bool) -> some View {
        HStack(spacing: ReaderHeaderLayout.actionSpacing) {
            HStack(spacing: ReaderHeaderLayout.pairSpacing) {
                if !usesOverflow {
                    annotationsHeaderButton
                }
                ReaderPillButton(symbol: "magnifyingglass", theme: theme) {
                    showSearch = true
                }
                .disabled(viewModel.book == nil)
                .keyboardShortcut(isActive ? KeyboardShortcut("f", modifiers: .command) : nil)
                .accessibilityIdentifier("epubSearchButton")
                .accessibilityLabel(String(localized: "reader.search", defaultValue: "Search",
                                           bundle: L10n.bundle, locale: L10n.locale))
                if usesOverflow {
                    readAloudHeaderButton
                }
            }
            .readerHeaderPill(theme: theme)

            if usesOverflow {
                headerOverflowMenu
            } else {
                HStack(spacing: ReaderHeaderLayout.pairSpacing) {
                    ReaderPillButton(symbol: "textformat.size", theme: theme) { showSheet = true }
                        .disabled(viewModel.book == nil)
                        .accessibilityIdentifier("epubTypographyButton")
                        .accessibilityLabel(String(localized: "reader.appearance", defaultValue: "Reading Appearance",
                                                   bundle: L10n.bundle, locale: L10n.locale))
                    readAloudHeaderButton
                }
                .padding(.horizontal, 4)
                .readerHeaderPill(theme: theme)
            }

            HStack(spacing: ReaderHeaderLayout.pairSpacing) {
                ReaderPillButton(symbol: "chevron.left", theme: theme, isNavigation: true) {
                    viewModel.goPrev()
                }
                .disabled(!viewModel.canGoPrev)
                .accessibilityIdentifier("epubPrevButton")
                .accessibilityLabel(String(localized: "reader.previousChapter", defaultValue: "Previous Chapter",
                                           bundle: L10n.bundle, locale: L10n.locale))

                ReaderPillButton(symbol: "chevron.right", theme: theme, isNavigation: true) {
                    viewModel.goNext()
                }
                .disabled(!viewModel.canGoNext)
                .accessibilityIdentifier("epubNextButton")
                .accessibilityLabel(String(localized: "reader.nextChapter", defaultValue: "Next Chapter",
                                           bundle: L10n.bundle, locale: L10n.locale))
            }
            .readerHeaderPill(theme: theme)

            ReaderIconButton(symbol: "list.bullet", theme: theme) {
                openContents()
            }
            .disabled(viewModel.book == nil)
            .accessibilityIdentifier("epubTocButton")
            .accessibilityLabel(String(localized: "reader.contents", defaultValue: "Table of Contents",
                                       bundle: L10n.bundle, locale: L10n.locale))
        }
    }

    private var annotationsHeaderButton: some View {
        ReaderPillButton(symbol: "note.text", theme: theme, action: openAnnotationsFromHeader)
            .disabled(viewModel.book == nil)
            .accessibilityIdentifier("epubAnnotationsButton")
            .accessibilityLabel(String(localized: "annotations.title", defaultValue: "Notes & Highlights",
                                       bundle: L10n.bundle, locale: L10n.locale))
    }

    private var readAloudHeaderButton: some View {
        ReaderPillButton(symbol: "speaker.wave.2", theme: theme) {
            Task {
                guard let source = await viewModel.readAloudSource(), readAloudSource == nil else { return }
                readAloudSource = source
            }
        }
        .disabled(!viewModel.canReadAloud)
        .accessibilityIdentifier("epubReadAloudButton")
        .accessibilityLabel(String(localized: "readAloud.title", defaultValue: "Read Aloud",
                                   bundle: L10n.bundle, locale: L10n.locale))
    }

    private var headerOverflowMenu: some View {
        Menu {
            Button(action: openAnnotationsFromHeader) {
                Label(
                    String(localized: "annotations.title", defaultValue: "Notes & Highlights",
                           bundle: L10n.bundle, locale: L10n.locale),
                    systemImage: "note.text"
                )
            }
            Button { showSheet = true } label: {
                Label(
                    String(localized: "reader.appearance", defaultValue: "Reading Appearance",
                           bundle: L10n.bundle, locale: L10n.locale),
                    systemImage: "textformat.size"
                )
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.iconTint.opacity(viewModel.book == nil ? theme.disabledIconOpacity : 1))
                .frame(width: 28, height: 28)
                .background(theme.chipBackground, in: Circle())
            #if os(iOS)
                .a11yHitTarget()
            #endif
        }
        #if os(macOS)
        .menuStyle(.borderlessButton)
        #endif
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(viewModel.book == nil)
        .accessibilityLabel(String(localized: "readAloud.readerOptions", defaultValue: "Reading Options",
                                   bundle: L10n.bundle, locale: L10n.locale))
    }

    private func openAnnotationsFromHeader() {
        loadAnnotationsIfReady()
        showAnnotations = true
    }
}
