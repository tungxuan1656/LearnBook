import SwiftUI

struct AIStudySourcesSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: AIStudyViewModel
    @State private var showsBookPicker = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DesignTokens.spacing12) {
                    if viewModel.selectedSession == nil, !viewModel.isStandaloneMode {
                        Toggle(isOn: $viewModel.spoilerGuardEnabled) {
                            Label(
                                String(localized: "ai.spoiler.guarded", defaultValue: "Up to reading position",
                                       bundle: L10n.bundle, locale: L10n.locale),
                                systemImage: "eye.slash"
                            )
                        }
                        .padding(DesignTokens.spacing12)
                        .background(DesignTokens.surface, in: .rect(cornerRadius: DesignTokens.radiusLarge))
                        .disabled(viewModel.isStreaming || viewModel.isSelectedSessionReadOnly)
                        .accessibilityIdentifier("aiSpoilerGuardToggle")
                    } else if viewModel.attachmentStatuses.isEmpty {
                        Text(String(localized: "ai.attachment.empty", defaultValue: "No books attached.",
                                    bundle: L10n.bundle, locale: L10n.locale))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(DesignTokens.spacing12)
                            .background(DesignTokens.surface, in: .rect(cornerRadius: DesignTokens.radiusLarge))
                    } else {
                        attachedBooksStrip
                    }

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(DesignTokens.error)
                    }

                    if viewModel.canAttachMoreBooks {
                        Button {
                            showsBookPicker = true
                        } label: {
                            Label(
                                String(localized: "ai.attachment.addShort", defaultValue: "Add Book",
                                       bundle: L10n.bundle, locale: L10n.locale),
                                systemImage: "plus"
                            )
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(
                                DesignTokens.accent.opacity(0.1),
                                in: .rect(cornerRadius: DesignTokens.radiusLarge)
                            )
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(DesignTokens.accent)
                        .disabled(viewModel.isStreaming || viewModel.isUpdatingAttachment)
                        .accessibilityIdentifier("aiAddBookButton")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(DesignTokens.sidePadding)
            }
            .background(DesignTokens.backgroundWhite)
            .navigationTitle(String(localized: "ai.attachment.sources", defaultValue: "Sources",
                                    bundle: L10n.bundle, locale: L10n.locale))
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(String(
                            localized: "common.done", defaultValue: "Done",
                            bundle: L10n.bundle, locale: L10n.locale
                        )) { dismiss() }
                    }
                }
        }
        .sheet(isPresented: $showsBookPicker) {
            BookAttachmentPickerSheet(
                epubRepository: viewModel.epubRepository,
                pdfRepository: viewModel.pdfRepository,
                excludedBookKeys: viewModel.attachedBookKeys
            ) { item in
                Task { await viewModel.attachBook(item) }
            }
        }
        .alert(
            attachmentMutationAlertTitle,
            isPresented: Binding(
                get: { viewModel.pendingAttachmentMutation != nil },
                set: {
                    if !$0 {
                        viewModel.cancelPendingAttachmentMutation()
                    }
                }
            )
        ) {
            Button(attachmentMutationConfirmLabel) {
                let mutation = viewModel.pendingAttachmentMutation
                let session = viewModel.selectedSession
                Task { await viewModel.confirmPendingAttachmentMutation(mutation, expectedSession: session) }
            }
            Button(String(
                localized: "common.cancel", defaultValue: "Cancel",
                bundle: L10n.bundle, locale: L10n.locale
            ), role: .cancel) {
                viewModel.cancelPendingAttachmentMutation()
            }
        } message: {
            Text(attachmentMutationAlertMessage)
        }
    }

    var attachmentMutationAlertTitle: String {
        // swiftlint:disable switch_case_alignment
        switch viewModel.pendingAttachmentMutation {
            case .detach:
                return String(localized: "ai.attachment.detachTitle", defaultValue: "Detach Book?",
                              bundle: L10n.bundle, locale: L10n.locale)
            case .upgradeRevision:
                return String(localized: "ai.attachment.upgradeTitle", defaultValue: "Update to New Book Revision?",
                              bundle: L10n.bundle, locale: L10n.locale)
            case nil:
                return ""
        }
        // swiftlint:enable switch_case_alignment
    }

    var attachmentMutationConfirmLabel: String {
        // swiftlint:disable switch_case_alignment
        switch viewModel.pendingAttachmentMutation {
            case .detach:
                return String(localized: "ai.attachment.detachShort", defaultValue: "Detach",
                              bundle: L10n.bundle, locale: L10n.locale)
            case .upgradeRevision:
                return String(localized: "ai.attachment.upgrade", defaultValue: "Update to New Revision",
                              bundle: L10n.bundle, locale: L10n.locale)
            case nil:
                return ""
        }
        // swiftlint:enable switch_case_alignment
    }

    var attachmentMutationAlertMessage: String {
        // swiftlint:disable switch_case_alignment
        switch viewModel.pendingAttachmentMutation {
            case .detach:
                return String(
                    localized: "ai.attachment.detachDisclosure",
                    defaultValue: """
                    Detaching disables book tools on future turns. Excerpts and answers already in the \
                    conversation history remain in context. Start a new conversation if you want a completely \
                    clean context.
                    """,
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .upgradeRevision:
                return String(
                    localized: "ai.attachment.upgradeDisclosure",
                    defaultValue: """
                    Future turns will read from the new revision with Spoiler Guard reset to the beginning. \
                    Earlier excerpts in the history are not removed automatically; start a new conversation if \
                    you want a completely clean context.
                    """,
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case nil:
                return ""
        }
        // swiftlint:enable switch_case_alignment
    }

    private var attachedBooksStrip: some View {
        VStack(spacing: DesignTokens.spacing8) {
            ForEach(viewModel.attachmentStatuses, id: \.attachment?.alias) { status in
                if let att = status.attachment {
                    attachedBookRow(status: status, attachment: att)
                }
            }
        }
    }

    private func attachedBookRow(status: StudyAttachmentStatus, attachment: BookAttachment) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacing4) {
            HStack(spacing: DesignTokens.spacing8) {
                Image(systemName: attachment.format == .pdf ? "doc.richtext" : "book.closed")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DesignTokens.accent)
                    .frame(width: 32, height: 32)
                    .background(DesignTokens.accent.opacity(0.1), in: .rect(cornerRadius: DesignTokens.radiusSmall))
                    .accessibilityHidden(true)
                Text(status.displayTitle.isEmpty ? attachment.alias : status.displayTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(status.isReadOnly ? .secondary : .primary)
            }
            HStack(spacing: DesignTokens.spacing8) {
                attachmentRowTrailingControls(status: status, attachment: attachment)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DesignTokens.spacing12)
        .padding(.vertical, DesignTokens.spacing8)
        .background(DesignTokens.surface, in: .rect(cornerRadius: DesignTokens.radiusLarge))
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.radiusLarge)
                .strokeBorder(.primary.opacity(0.08))
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private func attachmentRowTrailingControls(status: StudyAttachmentStatus, attachment: BookAttachment) -> some View {
        if case .live = status {
            Button {
                Task {
                    await viewModel.toggleSpoilerGuard(
                        for: attachment,
                        enabled: !attachment.spoilerGuardEnabled
                    )
                }
            } label: {
                Label(
                    attachment.spoilerGuardEnabled
                        ? String(localized: "ai.spoiler.guardedShort", defaultValue: "Spoiler-Safe",
                                 bundle: L10n.bundle, locale: L10n.locale)
                        : String(localized: "ai.spoiler.wholeBookShort", defaultValue: "Whole Book",
                                 bundle: L10n.bundle, locale: L10n.locale),
                    systemImage: attachment.spoilerGuardEnabled ? "eye.slash" : "book"
                )
                .font(.caption2.weight(.medium))
                .foregroundStyle(attachment.spoilerGuardEnabled ? DesignTokens.accent : .secondary)
                .padding(.horizontal, DesignTokens.spacing8)
                .padding(.vertical, DesignTokens.spacing4)
                .background(
                    (attachment.spoilerGuardEnabled ? DesignTokens.accent : Color.secondary).opacity(0.12),
                    in: Capsule()
                )
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isStreaming || viewModel.isUpdatingAttachment)
            .accessibilityIdentifier("aiSpoilerGuardToggle.\(attachment.alias)")
        } else if viewModel.canUpgradeAttachment(status) {
            Button {
                viewModel.requestUpgradeAttachment(status)
            } label: {
                Text(String(localized: "ai.attachment.upgradeShort", defaultValue: "Update",
                            bundle: L10n.bundle, locale: L10n.locale))
                    .font(.caption2.weight(.semibold))
                    .frame(minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .foregroundStyle(DesignTokens.accent)
            .disabled(viewModel.isStreaming || viewModel.isUpdatingAttachment)
        } else if case .missingBook = status {
            Text(String(localized: "ai.attachment.missingShort", defaultValue: "Removed",
                        bundle: L10n.bundle, locale: L10n.locale))
                .font(.caption2)
                .foregroundStyle(.secondary)
        } else if case .staleRevision = status {
            Text(String(localized: "ai.attachment.staleShort", defaultValue: "Outdated",
                        bundle: L10n.bundle, locale: L10n.locale))
                .font(.caption2)
                .foregroundStyle(.orange)
        }

        Spacer(minLength: 0)
        detachButton(for: attachment)
    }

    private func detachButton(for attachment: BookAttachment) -> some View {
        Button {
            viewModel.requestDetachBook(attachment)
        } label: {
            Image(systemName: "xmark")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 26, height: 26)
                .background(.primary.opacity(0.06), in: .circle)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isStreaming || viewModel.isUpdatingAttachment)
        .accessibilityLabel(String(localized: "ai.attachment.detachShort", defaultValue: "Detach",
                                   bundle: L10n.bundle, locale: L10n.locale))
        .accessibilityIdentifier("aiDetachBook.\(attachment.alias)")
    }
}
