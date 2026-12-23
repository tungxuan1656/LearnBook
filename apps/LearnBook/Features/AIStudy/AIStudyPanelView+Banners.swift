import SwiftUI

extension AIStudyPanelView {
    var stopButton: some View {
        Button {
            Task { await viewModel.stopStreaming() }
        } label: {
            panelActionIcon("stop.fill", background: DesignTokens.error, foreground: .white)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "ai.composer.stop", defaultValue: "Stop",
                                   bundle: L10n.bundle, locale: L10n.locale))
        .accessibilityIdentifier("aiStopButton")
    }

    @ViewBuilder
    var bannersSection: some View {
        if !viewModel.isProviderConfigured {
            HStack(spacing: 8) {
                Image(systemName: "key.fill")
                    .foregroundStyle(.orange)
                Text(
                    String(localized: "ai.unconfigured.banner", defaultValue: "No AI API key or server configured.",
                           bundle: L10n.bundle, locale: L10n.locale)
                )
                .font(.caption)
                Spacer()
                Button(String(
                    localized: "ai.unconfigured.configure", defaultValue: "Settings",
                    bundle: L10n.bundle, locale: L10n.locale
                )) {
                    viewModel.showSettingsSheet = true
                }
                .font(.caption.weight(.semibold))
            }
            .modifier(StudyBannerStyle(color: .orange))
            .accessibilityIdentifier("aiUnconfiguredBanner")
        }

        if viewModel.attachmentStatuses.contains(where: {
            if case .missingBook = $0 {
                return true
            }
            return false
        }) {
            HStack(spacing: 8) {
                Image(systemName: "book.closed")
                    .foregroundStyle(.secondary)
                Text(
                    String(
                        localized: "ai.missingBook.banner",
                        defaultValue: "Book is no longer on this device (read-only).",
                        bundle: L10n.bundle,
                        locale: L10n.locale
                    )
                )
                .font(.caption)
                Spacer()
                Button(String(
                    localized: "ai.attachment.sources", defaultValue: "Sources",
                    bundle: L10n.bundle, locale: L10n.locale
                )) {
                    showsSources = true
                }
                .font(.caption.weight(.semibold))
                .disabled(viewModel.isStreaming || viewModel.isUpdatingAttachment)
            }
            .modifier(StudyBannerStyle(color: .secondary))
            .accessibilityIdentifier("aiMissingBookBanner")
        } else if viewModel.isSelectedSessionReadOnly {
            HStack(spacing: 8) {
                Image(systemName: "lock.doc")
                    .foregroundStyle(.secondary)
                Text(
                    !viewModel.isStandaloneMode && viewModel.isBookRevisionStale
                        ? String(
                            localized: "ai.readOnly.staleReaderBanner",
                            defaultValue: """
                            This book was updated — reopen it from Library or continue in Conversations.
                            """,
                            bundle: L10n.bundle, locale: L10n.locale
                        )
                        : String(
                            localized: "ai.readOnly.banner",
                            defaultValue: "Session belongs to an older book revision (read-only).",
                            bundle: L10n.bundle,
                            locale: L10n.locale
                        )
                )
                .font(.caption)
                Spacer()
                if viewModel.canUpgradeStaleAttachmentInPlace {
                    Button(String(
                        localized: "ai.attachment.sources", defaultValue: "Sources",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) {
                        showsSources = true
                    }
                    .font(.caption.weight(.semibold))
                    .disabled(viewModel.isStreaming || viewModel.isUpdatingAttachment)
                }
                if !viewModel.isStandaloneMode, !viewModel.isBookDeleted {
                    Button(String(
                        localized: "ai.session.new", defaultValue: "New Session",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) {
                        Task { await viewModel.createNewSession() }
                    }
                    .font(.caption.weight(.semibold))
                }
            }
            .modifier(StudyBannerStyle(color: .secondary))
            .accessibilityIdentifier("aiReadOnlyBanner")
        }

        if viewModel.sessionKind != .practice, viewModel.isSessionInterrupted,
           !viewModel.isStreaming, !viewModel.isSelectedSessionReadOnly,
           viewModel.isSelectedSessionTranscriptReady
        { // swiftlint:disable:this opening_brace
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.arrow.trianglehead.counterclockwise")
                    .foregroundStyle(.orange)
                Text(
                    String(localized: "ai.interrupted.banner", defaultValue: "The previous turn was interrupted.",
                           bundle: L10n.bundle, locale: L10n.locale)
                )
                .font(.caption)
                Spacer()
                Button(String(
                    localized: "common.retry", defaultValue: "Retry",
                    bundle: L10n.bundle, locale: L10n.locale
                )) {
                    Task { await viewModel.retryInterruptedTurn() }
                }
                .font(.caption.weight(.semibold))
                Button(String(
                    localized: "ai.interrupted.dismiss", defaultValue: "Dismiss",
                    bundle: L10n.bundle, locale: L10n.locale
                )) {
                    viewModel.dismissInterruptedBanner()
                }
                .font(.caption)
            }
            .modifier(StudyBannerStyle(color: .orange))
            .accessibilityIdentifier("aiInterruptedBanner")
        }

        if let error = viewModel.errorMessage {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                Text(error)
                    .font(.caption)
                    .lineLimit(3)
                Spacer()
                if !viewModel.isSelectedSessionTranscriptReady,
                   viewModel.sessionKind == .learn || viewModel.sessionKind == .practice
                { // swiftlint:disable:this opening_brace
                    Button(String(
                        localized: "ai.transcript.reload", defaultValue: "Reload",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) {
                        Task { await viewModel.reloadLearningTranscript() }
                    }
                    .font(.caption.weight(.semibold))
                    .disabled(viewModel.isBusyForTurn)
                } else {
                    Button(String(
                        localized: "common.close", defaultValue: "Close",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) {
                        viewModel.errorMessage = nil
                    }
                    .font(.caption)
                }
            }
            .modifier(StudyBannerStyle(color: .red))
        }
    }
}
