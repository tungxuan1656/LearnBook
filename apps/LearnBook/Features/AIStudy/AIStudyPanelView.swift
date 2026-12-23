import SwiftUI

struct AIStudyPanelView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    #if os(iOS)
    @State var isComposerFocused = false
    #else
    @FocusState var isComposerFocused: Bool
    #endif
    @State var showsLearningPlan = false
    @State var showsSources = false
    @State private var answerDraft = LearningAnswerDraft()
    @State private var followUp: AIStudyViewModel?
    @State private var showsCompanion = false
    @State private var showsReaderUnitUnlock = false
    @State var showsKnowledgeLibrary = false
    @State private var knowledgeSaveDraft: KnowledgeSaveDraft?
    @State var knowledgeReview: KnowledgeReview?
    @State var isReviewingKnowledge = false
    @Bindable var viewModel: AIStudyViewModel
    let settingsStore: SettingsStore
    var showsCloseButton = true
    var readerGoal: LearnReaderGoal?
    var onDiscardReaderGoal: (() -> Void)?
    var onOpenSource: ((StudySourcePeekRequest) -> Void)?
    let onClose: () -> Void

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                mainPanel(height: geometry.size.height)
                if showsCompanion, let followUp {
                    Divider()
                    followUpPanel(followUp)
                        .frame(width: min(420, geometry.size.width * 0.43))
                }
            }
        }
        .onGeometryChange(for: Bool.self) { $0.size.width >= 850 } action: { showsCompanion = $0 }
        .sheet(isPresented: Binding(
            get: { !showsCompanion && followUp != nil },
            set: {
                if !$0, !showsCompanion {
                    closeFollowUp()
                }
            }
        )) {
            if let followUp {
                followUpPanel(followUp).modifier(LearnFollowUpSheetSize())
            }
        }
        .sheet(isPresented: $showsKnowledgeLibrary) {
            KnowledgeManagementView(viewModel: viewModel, onOpenSource: onOpenSource)
        }
        .sheet(item: $knowledgeSaveDraft) { draft in
            KnowledgeManagementView(viewModel: viewModel, draft: draft, onOpenSource: onOpenSource)
        }
        .sheet(item: $knowledgeReview) { review in
            KnowledgeIntakeView(records: review.records, destination: review.destination, onSend: review.onSend)
        }
        .onDisappear { closeFollowUp() }
        .background(DesignTokens.backgroundWhite)
        .presentationDetents(viewModel.sessionKind == .learn || dynamicTypeSize.isAccessibilitySize
            ? [.large] : [.medium, .large])
        .task {
            viewModel.ensureBound()
            await viewModel.onPanelOpened()
        }
        .modifier(LearnReaderUnitUnlock(
            isPresented: $showsReaderUnitUnlock, goal: readerGoal, viewModel: viewModel, discard: onDiscardReaderGoal
        ))
        .onChange(of: viewModel.isSelectedSessionTranscriptReady, initial: true) { _, ready in
            guard ready else { return }
            if viewModel.selectedSession?.learning?.started == true {
                onDiscardReaderGoal?()
            } else if let readerGoal {
                showsReaderUnitUnlock = viewModel.applyReaderGoal(readerGoal)
            }
        }
        .sheet(isPresented: $viewModel.showSettingsSheet) {
            viewModel.refreshConfigurationState()
        } content: {
            AIConfigurationSheetView(settingsStore: settingsStore)
        }
        .sheet(isPresented: $showsLearningPlan) {
            if let teaching = viewModel.selectedSession?.learning?.teaching {
                TeachingPlanView(
                    teaching: teaching,
                    canSubmit: !viewModel.isBusyForTurn && !viewModel.isSelectedSessionReadOnly
                ) { decision, revision, instruction in
                    Task { await viewModel.submitLearnPlan(decision, revision: revision, instruction: instruction) }
                }
            } else if let plan = viewModel.selectedSession?.learning?.plan {
                LearningPlanView(plan: plan)
            }
        }
        .sheet(isPresented: $showsSources) {
            sourcesSheet
        }
        .alert(
            String(localized: "ai.consent.title", defaultValue: "Send Book Content to AI Provider?",
                   bundle: L10n.bundle, locale: L10n.locale),
            isPresented: $viewModel.showOutboundConsentAlert
        ) {
            Button(String(
                localized: "ai.consent.confirm", defaultValue: "Agree & Send",
                bundle: L10n.bundle, locale: L10n.locale
            )) {
                Task { await viewModel.acceptOutboundConsentAndContinue() }
            }
            Button(String(
                localized: "common.cancel", defaultValue: "Cancel",
                bundle: L10n.bundle, locale: L10n.locale
            ), role: .cancel) {
                viewModel.cancelOutboundConsent()
            }
        } message: {
            if let provider = viewModel.outboundConsentProvider {
                Text(
                    String(
                        localized: "ai.consent.message",
                        defaultValue: """
                        Your question, selected excerpt, session conversation history, and book sections read \
                        by AI tools will be sent to \(provider.name) (\(provider.finalChatCompletionsURLString)). \
                        Do you want to continue?
                        """,
                        bundle: L10n.bundle, locale: L10n.locale
                    )
                )
            }
        }
        .alert(
            String(localized: "ai.spoiler.unlockTitle", defaultValue: "Excerpt in Unread Section",
                   bundle: L10n.bundle, locale: L10n.locale),
            isPresented: Binding(
                get: { viewModel.pendingSpoilerPassage != nil },
                set: {
                    if !$0 {
                        viewModel.cancelUnlockSpoilerForPassage()
                    }
                }
            ),
            presenting: viewModel.pendingSpoilerPassage
        ) { passage in
            Button(String(
                localized: "ai.spoiler.unlockConfirm", defaultValue: "Enable Whole Book Mode",
                bundle: L10n.bundle, locale: L10n.locale
            )) {
                let sessionId = viewModel.selectedSessionId
                Task {
                    guard sessionId == viewModel.selectedSessionId else { return }
                    await viewModel.confirmUnlockSpoilerForPassage(passage)
                }
            }
            Button(String(
                localized: "common.cancel", defaultValue: "Cancel",
                bundle: L10n.bundle, locale: L10n.locale
            ), role: .cancel) {
                viewModel.cancelUnlockSpoilerForPassage()
                if readerGoal?.passage != nil {
                    onDiscardReaderGoal?()
                }
            }
        } message: { _ in
            Text(
                String(
                    localized: "ai.spoiler.unlockMessage",
                    defaultValue: """
                    Your selection is past your saved reading position. Disable Spoiler Guard to ask AI about \
                    this passage?
                    """,
                    bundle: L10n.bundle, locale: L10n.locale
                )
            )
        }
        .alert(
            String(localized: "ai.session.deleteTitle", defaultValue: "Delete This Study Session?",
                   bundle: L10n.bundle, locale: L10n.locale),
            isPresented: $viewModel.showDeleteSessionConfirm
        ) {
            Button(String(
                localized: "common.delete", defaultValue: "Delete",
                bundle: L10n.bundle, locale: L10n.locale
            ), role: .destructive) {
                Task { await viewModel.deleteSelectedSession() }
            }
            Button(String(
                localized: "common.cancel", defaultValue: "Cancel",
                bundle: L10n.bundle, locale: L10n.locale
            ), role: .cancel) {}
        } message: {
            Text(
                String(
                    localized: "ai.session.deleteMessage",
                    defaultValue: "All messages and quizzes in this session will be permanently deleted.",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            )
        }
        .accessibilityIdentifier("aiStudyPanel")
    }
}

private extension AIStudyPanelView {
    func mainPanel(height: CGFloat) -> some View {
        let pendingQuestion = viewModel.selectedSession?.learning?.pendingQuestion
        return VStack(spacing: 0) {
            ViewThatFits(in: .vertical) {
                panelChrome.fixedSize(horizontal: false, vertical: true)
                ScrollView { panelChrome }
                    .scrollDismissesKeyboard(.never)
            }
            .layoutPriority(2)
            if viewModel.sessionKind == .practice {
                practicePanel
            } else {
                lessonPanel(height: height)
            }
        }
        .onChange(of: pendingQuestion?.id) { _, _ in
            answerDraft = LearningAnswerDraft()
        }
    }

    var practicePanel: some View {
        VStack {
            if let state = viewModel.selectedSession?.practice {
                PracticeCards(viewModel: viewModel, state: state) { draft in
                    knowledgeSaveDraft = draft
                }
            } else if viewModel.isLoadingTranscript || viewModel.isBooting {
                ProgressView()
            }
            if viewModel.isStreaming {
                stopButton
            }
        }
        .frame(maxHeight: .infinity)
    }

    func lessonPanel(height: CGFloat) -> some View {
        VStack(spacing: 0) {
            AIStudyTranscriptListView(
                viewModel: viewModel,
                onOpenSource: onOpenSource,
                isComposerFocused: isComposerFocused,
                onDismissKeyboard: { isComposerFocused = false },
                onFollowUp: { entryId in
                    Task {
                        if let session = await viewModel.openLearnFollowUp(entryId: entryId) {
                            openCompanion(session)
                        }
                    }
                },
                onPractice: { entryId in
                    Task {
                        if let session = await viewModel.openPractice(entryId: entryId) {
                            openCompanion(session)
                        }
                    }
                },
                onSaveKnowledge: { item in
                    guard let sessionId = viewModel.selectedSessionId else { return }
                    knowledgeSaveDraft = KnowledgeSaveDraft(
                        origin: LearnFollowUpReference(sessionId: sessionId, entryId: item.id), excerpt: item.text
                    )
                }
            )
            .frame(minHeight: viewModel.visibleLearnQuestion == nil ? 72 : 0)
            lessonFooter(height: height)
        }
    }

    @ViewBuilder
    func lessonFooter(height: CGFloat) -> some View {
        let pendingQuestion = viewModel.selectedSession?.learning?.pendingQuestion
        if let question = viewModel.visibleLearnQuestion {
            LearningQuestionDock(
                question: question,
                draft: $answerDraft,
                canSubmit: !viewModel.isBusyForTurn && !viewModel.isSelectedSessionReadOnly,
                maxHeight: height * 0.8
            ) { answer in
                Task { await viewModel.submitLearnAnswer(answer) }
            }
            .id(question.id)
            .layoutPriority(1)
        } else if viewModel.sessionKind == .learn, viewModel.isStreaming, pendingQuestion != nil {
            HStack {
                Text(String(localized: "learn.answer.waiting", defaultValue: "Reviewing your answer…",
                            bundle: L10n.bundle, locale: L10n.locale))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                stopButton
            }
            .padding(.horizontal, DesignTokens.sidePadding)
        } else if viewModel.selectedSession?.learning?.teaching?.pendingPlan != nil {
            Button(String(
                localized: "learn.plan.review", defaultValue: "Review Proposed Plan",
                bundle: L10n.bundle, locale: L10n.locale
            )) {
                showsLearningPlan = true
            }
            .buttonStyle(.borderedProminent)
            .padding(DesignTokens.spacing12)
        } else if pendingQuestion == nil {
            composerArea
        }
    }

    func openCompanion(_ session: StudySessionSummary) {
        guard followUp?.selectedSessionId != session.id else { return }
        closeFollowUp()
        followUp = AIStudyViewModel(
            pinnedSessionId: session.id,
            sessionKind: session.kind,
            coordinator: viewModel.coordinator,
            settingsStore: settingsStore,
            epubRepository: viewModel.epubRepository,
            pdfRepository: viewModel.pdfRepository,
            progressStore: viewModel.progressStore
        )
    }

    func closeFollowUp() {
        followUp?.teardown()
        followUp = nil
    }

    func followUpPanel(_ companion: AIStudyViewModel) -> AnyView {
        AnyView(VStack(spacing: 0) {
            HStack {
                Text(companion.sessionKind == .practice
                    ? String(localized: "practice.title", defaultValue: "Practice",
                             bundle: L10n.bundle, locale: L10n.locale)
                    : String(localized: "learn.followUp", defaultValue: "Ask follow-up",
                             bundle: L10n.bundle, locale: L10n.locale))
                    .font(.headline)
                Spacer()
                if companion.sessionKind == .practice {
                    Button(String(
                        localized: "practice.new", defaultValue: "New Practice",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) {
                        Task {
                            if let session = await companion.openPractice(entryId: nil) {
                                openCompanion(session)
                            }
                        }
                    }
                    .disabled(companion.isBusyForTurn)
                }
                Button(String(localized: "common.close", defaultValue: "Close",
                              bundle: L10n.bundle, locale: L10n.locale), action: closeFollowUp)
                    .buttonStyle(.borderless)
            }
            .padding(DesignTokens.spacing12)
            Divider()
            AIStudyPanelView(
                viewModel: companion,
                settingsStore: settingsStore,
                showsCloseButton: false,
                onOpenSource: onOpenSource,
                onClose: closeFollowUp
            )
            .onChange(of: companion.didDeletePinnedSession) { _, deleted in
                if deleted {
                    closeFollowUp()
                }
            }
            .id(companion.ownerId)
        })
    }

    var panelChrome: some View {
        VStack(spacing: 0) {
            panelHeader
                .padding(.horizontal, DesignTokens.sidePadding)
                .padding(.top, showsCloseButton && horizontalSizeClass == .compact ? DesignTokens.spacing12 : 0)
                .padding(.bottom, DesignTokens.spacing4)
                .background(DesignTokens.surface)
            Divider()
            bannersSection
        }
    }
}
