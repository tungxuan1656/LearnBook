import SwiftUI

extension AIStudyPanelView {
    var composerPlaceholder: String {
        if viewModel.sessionKind == .learn {
            return viewModel.selectedSession?.learning?.started == true
                ? String(localized: "learn.continue.placeholder", defaultValue: "What would you like to study next?",
                         bundle: L10n.bundle, locale: L10n.locale)
                : String(
                    localized: "learn.goal.placeholder",
                    defaultValue: "What do you want to learn? Mention a chapter, page, or topic…",
                    bundle: L10n.bundle, locale: L10n.locale
                )
        }
        return viewModel.hasActiveBookAttachment
            ? String(localized: "ai.composer.placeholder", defaultValue: "Ask AI about this book...",
                     bundle: L10n.bundle, locale: L10n.locale)
            : String(localized: "ai.composer.standalonePlaceholder", defaultValue: "Ask AI a question...",
                     bundle: L10n.bundle, locale: L10n.locale)
    }

    var composerArea: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacing8) {
            if let passage = viewModel.attachedPassage {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(
                            String(localized: "ai.passage.attached", defaultValue: "Attached Excerpt",
                                   bundle: L10n.bundle, locale: L10n.locale)
                        )
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(DesignTokens.accent)
                        Text(passage.text)
                            .font(.caption)
                            .lineLimit(2)
                            .foregroundStyle(.secondary)
                        if let note = passage.noteText, !note.isEmpty {
                            Text(note)
                                .font(.caption2)
                                .lineLimit(1)
                                .foregroundStyle(.primary)
                        }
                    }
                    Spacer()
                    Button {
                        viewModel.removeAttachedPassage()
                        if readerGoal?.passage != nil {
                            onDiscardReaderGoal?()
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(DesignTokens.spacing12)
                .background(DesignTokens.accent.opacity(0.10), in: .rect(cornerRadius: DesignTokens.radiusMedium))
            }

            HStack(alignment: .bottom, spacing: DesignTokens.spacing4) {
                composerField

                if viewModel.isStreaming {
                    stopButton
                } else {
                    Button {
                        Task { await sendComposerDraft() }
                    } label: {
                        panelActionIcon(
                            "arrow.up",
                            background: viewModel.canSendDraft ? DesignTokens.accent : .primary.opacity(0.08),
                            foreground: viewModel.canSendDraft ? .white : .secondary
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(!viewModel.canSendDraft || isReviewingKnowledge)
                    .accessibilityLabel(String(localized: "ai.composer.send", defaultValue: "Send",
                                               bundle: L10n.bundle, locale: L10n.locale))
                    .accessibilityIdentifier("aiSendButton")
                }
            }
            .padding(DesignTokens.spacing4)
            .background(DesignTokens.surface, in: .rect(cornerRadius: DesignTokens.radiusSheet))
            .overlay {
                RoundedRectangle(cornerRadius: DesignTokens.radiusSheet)
                    .strokeBorder(isComposerFocused ? DesignTokens.accent : DesignTokens.border)
                    .allowsHitTesting(false)
            }
        }
        .padding(.horizontal, DesignTokens.sidePadding)
        .padding(.vertical, DesignTokens.spacing8)
    }

    func sendComposerDraft() async {
        guard viewModel.sessionKind == .learn, viewModel.selectedSession?.learning?.started != true else {
            await viewModel.sendDraft()
            return
        }
        guard !isReviewingKnowledge else { return }
        isReviewingKnowledge = true
        defer { isReviewingKnowledge = false }
        let draft = viewModel.draftText
        let passage = viewModel.attachedPassage
        knowledgeReview = await viewModel.reviewKnowledge(goal: draft) { intake in
            guard viewModel.draftText == draft, viewModel.attachedPassage == passage else { return }
            Task { await viewModel.sendDraft(knowledge: intake) }
        }
    }

    @ViewBuilder
    var composerField: some View {
        #if os(iOS)
        Text(verbatim: "\(viewModel.draftText) ")
            .font(.body)
            .lineLimit(1 ... (dynamicTypeSize.isAccessibilitySize ? 2 : 5))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, DesignTokens.spacing12)
            .hidden()
            .accessibilityHidden(true)
            .overlay(alignment: .leading) {
                StudyComposerTextView(
                    text: $viewModel.draftText, isEditing: $isComposerFocused, label: composerPlaceholder
                )
            }
            .overlay(alignment: .leading) {
                if viewModel.draftText.isEmpty {
                    Text(composerPlaceholder)
                        .font(.body)
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, DesignTokens.spacing4)
                        .lineLimit(1)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .padding(.leading, DesignTokens.spacing12)
            .disabled(viewModel.isStreaming || viewModel.isSelectedSessionReadOnly)
        #else
        TextField(composerPlaceholder, text: $viewModel.draftText, axis: .vertical)
            .lineLimit(1 ... 5)
            .font(.body)
            .textFieldStyle(.plain)
            .focused($isComposerFocused)
            .padding(.leading, DesignTokens.spacing16)
            .padding(.vertical, DesignTokens.spacing12)
            .frame(minHeight: 44)
            .disabled(viewModel.isStreaming || viewModel.isSelectedSessionReadOnly)
            .accessibilityIdentifier("aiComposerTextField")
        #endif
    }
}
