import Foundation

extension AIStudyViewModel {
    var visibleLearnQuestion: LearningState.Question? {
        // Only a fresh snapshot can re-open a question after an ambiguous submission.
        guard sessionKind == .learn, !isStreaming, isSelectedSessionTranscriptReady else { return nil }
        return selectedSession?.learning?.pendingQuestion
    }

    var emptyPrompt: (title: String, subtitle: String) {
        if sessionKind == .learn {
            return (
                String(localized: "learn.empty.title", defaultValue: "No lessons yet",
                       bundle: L10n.bundle, locale: L10n.locale),
                String(
                    localized: "learn.empty.description",
                    defaultValue: "Set a goal. AI will ask one question at a time and adapt to your answers.",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            )
        }
        if sessionKind == .followUp {
            return (
                String(localized: "learn.followUp.emptyTitle", defaultValue: "Follow up on this lesson",
                       bundle: L10n.bundle, locale: L10n.locale),
                String(
                    localized: "learn.followUp.emptySubtitle",
                    defaultValue: "Ask a question about this explanation.",
                    bundle: L10n.bundle,
                    locale: L10n.locale
                )
            )
        }
        return (
            String(localized: "ai.empty.title", defaultValue: "Ask, discuss, or explore deeper with AI",
                   bundle: L10n.bundle, locale: L10n.locale),
            String(
                localized: "ai.empty.subtitle",
                defaultValue: "Select a passage in the book and choose “Ask AI”, or type a question below.",
                bundle: L10n.bundle, locale: L10n.locale
            )
        )
    }

    func applyReaderGoal(_ goal: LearnReaderGoal) -> Bool {
        guard isSelectedSessionTranscriptReady, draftText.isEmpty, pendingSpoilerPassage == nil else { return false }
        if let passage = goal.passage {
            requestAskAI(passage: passage)
            if attachedPassage != nil {
                draftText = goal.text
            }
        } else {
            guard let context = makeTurnContexts().first(where: {
                $0.bookKey == goal.bookKey && $0.importId == goal.importId
            }) else {
                errorMessage = BookToolError.revisionMismatch.localizedDescription
                return false
            }
            if context.spoilerGuardEnabled, goal.unitIndex > context.maxAllowedUnit {
                return true
            }
            draftText = goal.text
        }
        return false
    }

    func unlockReaderUnit(_ goal: LearnReaderGoal) async {
        guard let attachment = selectedSession?.attachments.first(where: goal.matches) else {
            errorMessage = BookToolError.revisionMismatch.localizedDescription
            return
        }
        if attachment.spoilerGuardEnabled {
            guard await toggleSpoilerGuard(for: attachment, enabled: false) else { return }
        }
        if draftText.isEmpty {
            draftText = goal.text
        }
    }

    func openLearnFollowUp(entryId: Int) async -> StudySessionSummary? {
        guard sessionKind == .learn, !isStreaming, !isCreatingSession,
              let sessionId = selectedSessionId else { return nil }
        isCreatingSession = true
        defer {
            isCreatingSession = false
            if pendingSessionRefresh {
                Task { await drainPendingSessionRefreshIfIdle() }
            }
        }
        do {
            let reference = LearnFollowUpReference(sessionId: sessionId, entryId: entryId)
            let sessions = try await coordinator.listSessions(bookKey: nil)
            if let existing = sessions.first(where: { $0.followUp == reference }) {
                return existing
            }
            guard !isSelectedSessionReadOnly else {
                errorMessage = readOnlyStatusMessage
                return nil
            }
            guard let model = activeModelSelection ?? fallbackModelForSessionCreation() else {
                showSettingsSheet = true
                return nil
            }
            return try await coordinator.createSession(
                context: nil,
                title: String(localized: "learn.followUp", defaultValue: "Ask follow-up",
                              bundle: L10n.bundle, locale: L10n.locale),
                presetId: .qaTutor,
                model: model,
                kind: .followUp,
                followUp: reference
            )
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func openPractice(entryId: Int?) async -> StudySessionSummary? {
        guard sessionKind == .learn || sessionKind == .practice, !isBusyForTurn,
              let session = selectedSession else { return nil }
        guard let model = activeModelSelection ?? fallbackModelForSessionCreation() else {
            showSettingsSheet = true
            return nil
        }
        isCreatingSession = true
        defer { isCreatingSession = false }
        let contexts = makeTurnContexts()
        let origin = entryId.flatMap { id in
            session.kind == .learn && !isSelectedSessionReadOnly && contexts.count == session.attachments
                .count && contexts.count <= 1
                ? LearnFollowUpReference(sessionId: session.id, entryId: id) : nil
        }
        let context = origin == nil ? nil : contexts.first
        do {
            return try await coordinator.createSession(
                context: context,
                bookTitle: context?.bookTitle ?? "",
                title: String(localized: "practice.title", defaultValue: "Practice",
                              bundle: L10n.bundle, locale: L10n.locale),
                presetId: .qaTutor,
                model: model,
                kind: .practice,
                practiceOrigin: origin
            )
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func turnMode(for action: PendingAISendAction, requestId: String) -> StudyTurnMode? {
        if case let .practice(practiceAction, fence, _, _) = action {
            return .practice(practiceAction, fence, requestId: requestId, knowledgeIds: action.knowledge?.ids ?? [])
        }
        if sessionKind == .followUp {
            return .followUp
        }
        guard sessionKind == .learn else { return .chat }
        if case let .learnPlan(decision, revision, instruction) = action {
            return .learnPlan(decision, revision: revision, instruction: instruction, requestId: requestId)
        }
        if case let .learnAnswer(answer) = action {
            return .learn(answer, requestId: requestId)
        }
        return .learn(nil, requestId: requestId, knowledgeIds: action.knowledge?.ids ?? [])
    }

    func isProviderReady(_ provider: AIProviderConfig) -> Bool {
        guard !provider.models.isEmpty else { return false }
        if !provider.requiresAPIKey {
            return true
        }
        let key = try? keyStore.readKey(forProvider: provider.id)
        return !(key ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func fallbackModelForSessionCreation() -> ActiveModelSelection? {
        let provider = settingsStore.allProviders().first { !$0.models.isEmpty }
            ?? AIProviderConfig.builtInProviders.first
        guard let provider, let firstModel = provider.models.first else { return nil }
        return ActiveModelSelection(providerId: provider.id, modelId: firstModel.id)
    }
}
