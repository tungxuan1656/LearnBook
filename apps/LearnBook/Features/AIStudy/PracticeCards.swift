import SwiftUI

struct PracticeCards: View {
    let viewModel: AIStudyViewModel
    let state: PracticeState
    var onSaveKnowledge: ((KnowledgeSaveDraft) -> Void)?
    @State private var topic = ""
    @State private var knowledgeReview: KnowledgeReview?
    @State private var isReviewingKnowledge = false

    private var canAct: Bool {
        !isReviewingKnowledge && !viewModel.isBusyForTurn && !viewModel.isSelectedSessionReadOnly && viewModel
            .isSelectedSessionTranscriptReady
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.spacing12) {
                if let seed = state.seed {
                    Text(String(localized: "practice.lessonContext", defaultValue: "Lesson content to send",
                                bundle: L10n.bundle, locale: L10n.locale))
                        .font(.headline)
                    Text(seed.excerpt)
                    if let provider = viewModel.activeProvider {
                        Text(provider.finalChatCompletionsURLString).font(.footnote).foregroundStyle(.secondary)
                    }
                } else if let title = state.topic {
                    Text(title).font(.headline)
                }
                ForEach(state.exercises) { exercise in
                    PracticeExerciseCard(exercise: exercise) {
                        if exercise.id == state.exercises.last?.id, exercise.conclusion == nil {
                            PracticeAnswerControls(
                                exercise: exercise,
                                canAct: canAct && state.pending == nil,
                                send: send,
                                save: { draft in
                                    Task { await viewModel.savePracticeDraft(draft, fence: state.fence) }
                                }
                            )
                            .id(exercise.attempts.count)
                        }
                        if let conclusion = exercise.conclusion, let entryId = conclusion.entryId,
                           let sessionId = viewModel.selectedSessionId, let onSaveKnowledge
                        { // swiftlint:disable:this opening_brace
                            Button(
                                String(localized: "knowledge.save", defaultValue: "Save Knowledge",
                                       bundle: L10n.bundle, locale: L10n.locale),
                                systemImage: "bookmark"
                            ) {
                                onSaveKnowledge(KnowledgeSaveDraft(
                                    origin: LearnFollowUpReference(sessionId: sessionId, entryId: entryId),
                                    excerpt: conclusion.feedback + "\n\n" + conclusion.solution
                                ))
                            }
                            .buttonStyle(.borderless)
                            .disabled(!canAct)
                        }
                    }
                }
                if state.pending != nil {
                    if !viewModel.isStreaming {
                        Button(String(
                            localized: "common.retry", defaultValue: "Retry",
                            bundle: L10n.bundle, locale: L10n.locale
                        )) { send(.retry) }
                            .disabled(!canAct)
                    }
                } else if state.exercises.last?.conclusion != nil {
                    Button(String(
                        localized: "practice.next", defaultValue: "Next Problem",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) { send(.next) }
                        .buttonStyle(.borderedProminent)
                        .disabled(!canAct)
                } else if state.exercises.isEmpty, state.seed != nil {
                    Button(String(
                        localized: "practice.sendLesson", defaultValue: "Send Content & Start Practice",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) {
                        send(.startLesson)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canAct || viewModel.activeProvider == nil)
                } else if state.exercises.isEmpty {
                    TextField(String(localized: "practice.topic", defaultValue: "Topic to practice",
                                     bundle: L10n.bundle, locale: L10n.locale), text: $topic)
                        .textFieldStyle(.roundedBorder)
                    Button(String(
                        localized: "practice.start", defaultValue: "Start Practice",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) { send(.start(topic)) }
                        .buttonStyle(.borderedProminent)
                        .disabled(!canAct || topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                            topic.utf16.count > 500)
                }
            }
            .padding(DesignTokens.sidePadding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .sheet(item: $knowledgeReview) { review in
            KnowledgeIntakeView(records: review.records, destination: review.destination, onSend: review.onSend)
        }
    }

    private func send(_ action: PracticeAction) {
        let destination = state.seed == nil ? nil : viewModel.activeProvider?.studyReuseDestination
        Task {
            let goal: String?
            if case let .start(topic) = action {
                goal = topic
            } else {
                goal = action == .startLesson ? state.seed?.excerpt : nil
            }
            guard let goal else {
                await viewModel.submitPractice(action, fence: state.fence, destination: destination)
                return
            }
            guard !isReviewingKnowledge else { return }
            isReviewingKnowledge = true
            defer { isReviewingKnowledge = false }
            knowledgeReview = await viewModel.reviewKnowledge(goal: goal) { intake in
                Task {
                    await viewModel.submitPractice(
                        action,
                        fence: state.fence,
                        destination: destination,
                        knowledge: intake
                    )
                }
            }
        }
    }
}

private struct PracticeExerciseCard<Controls: View>: View {
    let exercise: PracticeState.Exercise
    @ViewBuilder let controls: () -> Controls

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacing8) {
            Text(exercise.problem).font(.headline).accessibilityAddTraits(.isHeader)
            ForEach(exercise.hints.indices, id: \.self) { index in
                Label(exercise.hints[index], systemImage: "lightbulb")
            }
            ForEach(exercise.attempts.indices, id: \.self) { index in
                let attempt = exercise.attempts[index]
                Divider()
                Text(attempt.answer)
                if let feedback = attempt.feedback {
                    Text(feedback).foregroundStyle(.secondary)
                }
            }
            if let conclusion = exercise.conclusion {
                Divider()
                Text(String(localized: "practice.solution", defaultValue: "Solution",
                            bundle: L10n.bundle, locale: L10n.locale)).font(.headline)
                if conclusion.outcome == "skipped" {
                    Text(conclusion.feedback).foregroundStyle(.secondary)
                }
                Text(conclusion.solution)
            }
            controls()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DesignTokens.spacing16)
        .background(DesignTokens.surface, in: .rect(cornerRadius: DesignTokens.radiusLarge))
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.radiusLarge)
                .strokeBorder(DesignTokens.border)
                .allowsHitTesting(false)
        }
    }
}

private struct PracticeAnswerControls: View {
    let exercise: PracticeState.Exercise
    let canAct: Bool
    let send: (PracticeAction) -> Void
    let save: (String) -> Void
    @State private var draft = ""

    var body: some View {
        TextField(
            String(localized: "practice.answer", defaultValue: "Your answer",
                   bundle: L10n.bundle, locale: L10n.locale),
            text: $draft,
            axis: .vertical
        )
        .lineLimit(3 ... 8)
        .textFieldStyle(.roundedBorder)
        .disabled(!canAct)
        .onAppear { draft = exercise.draft ?? "" }
        .onChange(of: exercise.draft) { previous, saved in
            if draft == (previous ?? "") {
                draft = saved ?? ""
            }
        }
        VStack(alignment: .leading, spacing: DesignTokens.spacing8) {
            ViewThatFits(in: .horizontal) {
                HStack { answerActions }
                    .fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading) { answerActions }
            }
            Menu {
                Button(String(
                    localized: "practice.saveDraft", defaultValue: "Save Draft",
                    bundle: L10n.bundle, locale: L10n.locale
                )) { save(draft) }
                    .disabled(draft == (exercise.draft ?? "") || draft.utf16.count > 4000)
                Button(String(
                    localized: "practice.conclude", defaultValue: "Show Solution",
                    bundle: L10n.bundle, locale: L10n.locale
                )) { send(.conclude) }
            } label: {
                Label(
                    String(localized: "practice.moreActions", defaultValue: "Exercise Options",
                           bundle: L10n.bundle, locale: L10n.locale),
                    systemImage: "ellipsis.circle"
                )
            }
            .buttonStyle(.borderless)
        }
        .disabled(!canAct)
    }

    @ViewBuilder private var answerActions: some View {
        Button(String(
            localized: "practice.submit", defaultValue: "Submit Answer",
            bundle: L10n.bundle, locale: L10n.locale
        )) { send(.submit(draft)) }
            .buttonStyle(.borderedProminent)
            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || draft.utf16.count > 4000)
        Button(String(
            localized: "practice.hint", defaultValue: "Hint",
            bundle: L10n.bundle, locale: L10n.locale
        )) { send(.hint) }
            .buttonStyle(.bordered)
    }
}
