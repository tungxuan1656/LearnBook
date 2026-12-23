import Foundation

extension Notification.Name {
    static let learnbookStudySessionsDidChange = Notification.Name("com.tungxuan.learnbook.studySessionsDidChange")
}

nonisolated enum StudyCoordinatorError: LocalizedError, Equatable {
    case missingEngineBundle
    case bookMutationInProgress
    case anotherTurnActive

    var errorDescription: String? {
        // swiftlint:disable switch_case_alignment
        switch self {
            case .missingEngineBundle:
                return String(
                    localized: "ai.error.missingEngine",
                    defaultValue: "The pi-mobile AI bundle was not found in the app.",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .bookMutationInProgress:
                return String(
                    localized: "ai.error.bookBusy",
                    defaultValue: "The book is being updated or deleted. Please wait until it finishes.",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .anotherTurnActive:
                return String(
                    localized: "ai.error.anotherTurnActive",
                    defaultValue: "Another AI turn is currently running. Wait for it to finish or stop it first.",
                    bundle: L10n.bundle, locale: L10n.locale
                )
        }
        // swiftlint:enable switch_case_alignment
    }
}

/// Clean boundary for `LibraryViewModel` book mutation reservations and active-turn invalidation.
@MainActor
protocol StudySessionCleanup: AnyObject {
    func reserveBookMutation(bookKey: String) -> Bool
    func releaseBookMutation(bookKey: String)
    func invalidateActiveTurn(forBookKey bookKey: String) async
}

/// Clean boundary for `AIStudyViewModel` and `ConversationsListViewModel` to drive the shared embedded `PiEngine`.
@MainActor
protocol StudyEngineControlling: AnyObject {
    var isTurnActive: Bool { get }
    func registerEventHandler(ownerId: UUID, handler: @escaping (PiEngineStreamEvent) -> Void)
    func unregisterEventHandler(ownerId: UUID)
    func registerTerminationHandler(ownerId: UUID, handler: @escaping (PiOpenSnapshot?) -> Void)
    func unregisterTerminationHandler(ownerId: UUID)
    func ensureStarted(providers: [AIProviderConfig]) async throws -> PiOpenSnapshot
    func syncProvidersIfIdle(_ providers: [AIProviderConfig]) async
    func listSessions(bookKey: String?) async throws -> [StudySessionSummary]
    func transcript(
        sessionId: Int, limit: Int?, beforeEntryId: Int?, learnRequestId: String?
    ) async throws -> PiTranscriptSnapshot
    // swiftlint:disable:next function_parameter_count
    func createSession(
        context: TurnBookContext?,
        bookTitle: String,
        title: String,
        presetId: StudyPromptPresetID,
        model: ActiveModelSelection,
        kind: StudySessionKind,
        followUp: LearnFollowUpReference?,
        practiceOrigin: LearnFollowUpReference?
    ) async throws -> StudySessionSummary
    func updateAttachments(
        sessionId: Int,
        expectedAliases: [String],
        expectedNextAliasIndex: Int,
        fencedBookKeys: Set<String>,
        action: StudyAttachmentMutationAction
    ) async throws -> StudySessionSummary
    func renameSession(sessionId: Int, title: String) async throws
    func savePracticeDraft(sessionId: Int, fence: PracticeFence, draft: String) async throws
    func deleteSession(sessionId: Int) async throws
    func knowledge(_ action: KnowledgeAction) async throws -> [KnowledgeRecord]
    // swiftlint:disable:next function_parameter_count
    func sendTurn(
        ownerId: UUID,
        sessionId: Int,
        contexts: [TurnBookContext],
        userSources: [StudySourceReference],
        text: String?,
        continueInterrupted: Bool,
        presetId: StudyPromptPresetID,
        presetPrompt: String,
        model: ActiveModelSelection,
        provider: AIProviderConfig,
        providers: [AIProviderConfig],
        thinkingLevel: AIThinkingLevel,
        mode: StudyTurnMode?
    ) async throws -> PiTurnResult
    func stopTurn(ownerId: UUID, sessionId: Int?) async
}

extension StudyEngineControlling {
    func transcript(
        sessionId: Int, limit: Int? = nil, beforeEntryId: Int? = nil
    ) async throws -> PiTranscriptSnapshot {
        try await transcript(sessionId: sessionId, limit: limit, beforeEntryId: beforeEntryId, learnRequestId: nil)
    }

    func createSession(
        context: TurnBookContext?,
        bookTitle: String = "",
        title: String,
        presetId: StudyPromptPresetID,
        model: ActiveModelSelection,
        kind: StudySessionKind = .chat,
        followUp: LearnFollowUpReference? = nil,
        practiceOrigin: LearnFollowUpReference? = nil
    ) async throws -> StudySessionSummary {
        try await createSession(
            context: context, bookTitle: bookTitle, title: title, presetId: presetId,
            model: model, kind: kind, followUp: followUp, practiceOrigin: practiceOrigin
        )
    }

    // swiftlint:disable:next function_parameter_count
    func sendTurn(
        ownerId: UUID,
        sessionId: Int,
        context: TurnBookContext?,
        text: String?,
        continueInterrupted: Bool,
        presetId: StudyPromptPresetID,
        presetPrompt: String,
        model: ActiveModelSelection,
        provider: AIProviderConfig,
        providers: [AIProviderConfig],
        thinkingLevel: AIThinkingLevel
    ) async throws -> PiTurnResult {
        try await sendTurn(
            ownerId: ownerId,
            sessionId: sessionId,
            contexts: context.map { [$0] } ?? [],
            userSources: [],
            text: text,
            continueInterrupted: continueInterrupted,
            presetId: presetId,
            presetPrompt: presetPrompt,
            model: model,
            provider: provider,
            providers: providers,
            thinkingLevel: thinkingLevel,
            mode: nil
        )
    }
}

extension PiEngineCoordinator {
    func savePracticeDraft(sessionId: Int, fence: PracticeFence, draft: String) async throws {
        try await resolveOrCreateEngine().savePracticeDraft(sessionId: sessionId, fence: fence, draft: draft)
        postSessionsDidChange(sessionId: sessionId)
    }

    func renameSession(sessionId: Int, title: String) async throws {
        try await resolveOrCreateEngine().renameSession(sessionId: sessionId, title: title)
        postSessionsDidChange(sessionId: sessionId)
    }

    func postSessionsDidChange(sessionId: Int) {
        notificationCenter.post(
            name: .learnbookStudySessionsDidChange,
            object: self,
            userInfo: ["sessionId": sessionId]
        )
    }
}
