import SwiftUI

struct LearningAnswerDraft {
    var selection: Int?
    var confidence = 50.0
    var reasoning = ""
}

struct LearningQuestionDock: View {
    let question: LearningState.Question
    let canSubmit: Bool
    let maxHeight: CGFloat
    let submit: (LearnAnswer) -> Void

    @Binding var draft: LearningAnswerDraft
    @State private var isExpanded: Bool
    @State private var showsReasoning = false
    @State private var showsFullPrompt = false

    init(
        question: LearningState.Question,
        draft: Binding<LearningAnswerDraft>,
        canSubmit: Bool,
        maxHeight: CGFloat,
        submit: @escaping (LearnAnswer) -> Void
    ) {
        self.question = question
        _draft = draft
        self.canSubmit = canSubmit
        self.maxHeight = maxHeight
        self.submit = submit
        _isExpanded = State(initialValue: question.stage == .probe || question.stage == .prediction)
    }

    var body: some View {
        CappedHeightLayout(maxHeight: isExpanded ? maxHeight : nil) {
            VStack(alignment: .leading, spacing: 0) {
                headerButton
                    .layoutPriority(2)
                if isExpanded {
                    expandedContent
                        .padding(.top, DesignTokens.spacing8)
                }
            }
            .padding(DesignTokens.spacing12)
        }
        .background(DesignTokens.surface, in: .rect(cornerRadius: DesignTokens.radiusSheet))
        .clipShape(.rect(cornerRadius: DesignTokens.radiusSheet))
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.radiusSheet)
                .strokeBorder(DesignTokens.accent.opacity(0.32))
                .allowsHitTesting(false)
        }
        .padding(.horizontal, DesignTokens.spacing8)
        .padding(.bottom, DesignTokens.spacing8)
        .accessibilityIdentifier("learnQuestionDock")
    }

    private var headerButton: some View {
        Button {
            withAnimation {
                isExpanded.toggle()
            }
        } label: {
            HStack(spacing: DesignTokens.spacing8) {
                Label(title, systemImage: "questionmark.circle")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(DesignTokens.accent)
                Spacer(minLength: DesignTokens.spacing8)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.primary)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var expandedContent: some View {
        if question.recall == true {
            VStack(alignment: .leading, spacing: DesignTokens.spacing8) {
                prompt
                FittingScrollLayout {
                    ScrollView {
                        recallField
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
                recallFooter
                    .layoutPriority(1)
            }
        } else {
            VStack(alignment: .leading, spacing: DesignTokens.spacing8) {
                prompt
                FittingScrollLayout {
                    ScrollView { answerOptions }
                        .scrollBounceBehavior(.basedOnSize)
                }
                VStack(alignment: .leading, spacing: DesignTokens.spacing8) {
                    answerControls
                    submitButton
                }
                .layoutPriority(1)
            }
        }
    }

    private var prompt: some View {
        CappedHeightLayout(maxHeight: maxHeight * 0.27, clampResult: false) {
            ViewThatFits(in: .vertical) {
                Text(question.prompt)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    showsFullPrompt = true
                } label: {
                    HStack(spacing: DesignTokens.spacing8) {
                        Text(question.prompt).lineLimit(2)
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
        }
        .font(.system(.footnote, design: .serif).weight(.semibold))
        .multilineTextAlignment(.leading)
        .accessibilityAddTraits(.isHeader)
        .layoutPriority(1)
        .sheet(isPresented: $showsFullPrompt) {
            NavigationStack {
                ScrollView { Text(question.prompt).frame(maxWidth: .infinity, alignment: .leading).padding() }
                    .navigationTitle(title)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(String(
                                localized: "common.done", defaultValue: "Done",
                                bundle: L10n.bundle, locale: L10n.locale
                            )) { showsFullPrompt = false }
                        }
                    }
            }
            .modifier(LearnFollowUpSheetSize())
        }
    }

    private var answerOptions: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacing4) {
            ForEach(question.options.indices, id: \.self) { index in
                option(question.options[index], index: index)
            }
            option(String(localized: "learn.unknown", defaultValue: "I don't know yet",
                          bundle: L10n.bundle, locale: L10n.locale), index: -1)
        }
    }

    private var answerControls: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DesignTokens.spacing12) {
                confidenceControl.frame(minWidth: 115)
                reasoningButton(fixedHorizontal: true)
            }
            VStack(alignment: .leading, spacing: 0) {
                confidenceControl
                reasoningButton(fixedHorizontal: false)
            }
        }
        .sheet(isPresented: $showsReasoning) {
            NavigationStack {
                TextEditor(text: $draft.reasoning)
                    .padding()
                    .accessibilityLabel(String(localized: "learn.reasoning.title", defaultValue: "Additional Reasoning",
                                               bundle: L10n.bundle, locale: L10n.locale))
                    .navigationTitle(String(localized: "learn.reasoning.title", defaultValue: "Additional Reasoning",
                                            bundle: L10n.bundle, locale: L10n.locale))
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(String(
                                localized: "common.done", defaultValue: "Done",
                                bundle: L10n.bundle, locale: L10n.locale
                            )) { showsReasoning = false }
                        }
                    }
            }
            .modifier(LearnFollowUpSheetSize())
        }
    }

    private var confidenceControl: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(String(localized: "learn.confidence", defaultValue: "Confidence: \(Int(draft.confidence))%",
                        bundle: L10n.bundle, locale: L10n.locale))
                .font(.footnote)
            Slider(value: $draft.confidence, in: 0 ... 100, step: 5) {
                Text(String(localized: "learn.confidence.label", defaultValue: "Confidence",
                            bundle: L10n.bundle, locale: L10n.locale))
            }
        }
    }

    private func reasoningButton(fixedHorizontal: Bool) -> some View {
        Button {
            showsReasoning = true
        } label: {
            Label(
                String(localized: "learn.reasoning.title", defaultValue: "Additional Reasoning",
                       bundle: L10n.bundle, locale: L10n.locale),
                systemImage: draft.reasoning.isEmpty ? "square.and.pencil" : "checkmark.bubble"
            )
            .font(.footnote.weight(.medium))
            .multilineTextAlignment(.leading)
            .frame(minHeight: 44, alignment: .leading)
            .fixedSize(horizontal: fixedHorizontal, vertical: false)
        }
        .buttonStyle(.borderless)
    }

    private var recallField: some View {
        TextField(String(localized: "learn.recall.placeholder", defaultValue: "Write your answer",
                         bundle: L10n.bundle, locale: L10n.locale),
                  text: $draft.reasoning, axis: .vertical)
            .textFieldStyle(.roundedBorder)
            .lineLimit(2 ... 4)
    }

    private var recallFooter: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacing4) {
            confidenceControl
            Button(String(
                localized: "learn.submit", defaultValue: "Submit Answer",
                bundle: L10n.bundle, locale: L10n.locale
            )) { submitRecall(unknown: false) }
                .buttonStyle(.borderedProminent)
                .disabled(!canSubmit || draft.reasoning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    || draft.reasoning.utf16.count > 2000)
            Button(String(
                localized: "learn.unknown", defaultValue: "I don't know yet",
                bundle: L10n.bundle, locale: L10n.locale
            )) { submitRecall(unknown: true) }
                .disabled(!canSubmit)
        }
    }

    private func submitRecall(unknown: Bool) {
        submit(LearnAnswer(questionId: question.id, option: nil, confidence: unknown ? 0 : Int(draft.confidence),
                           reasoning: "", recallText: unknown ? "" : draft.reasoning))
    }

    private var submitButton: some View {
        Button {
            guard let selection = draft.selection else { return }
            submit(LearnAnswer(
                questionId: question.id,
                option: selection >= 0 ? selection : nil,
                confidence: Int(draft.confidence),
                reasoning: draft.reasoning
            ))
        } label: {
            Text(String(localized: "learn.submit", defaultValue: "Submit Answer",
                        bundle: L10n.bundle, locale: L10n.locale))
                .font(.footnote.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 32)
        }
        .buttonStyle(.borderedProminent)
        .disabled(!canSubmit || draft.selection == nil || draft.reasoning.utf16.count > 2000)
    }

    private var title: String {
        if question.stage == .probe {
            return String(localized: "learn.probe", defaultValue: "Knowledge Check",
                          bundle: L10n.bundle, locale: L10n.locale)
        }
        if question.stage == .prediction {
            return String(localized: "learn.prediction", defaultValue: "Make a Prediction",
                          bundle: L10n.bundle, locale: L10n.locale)
        }
        return String(localized: "learn.check", defaultValue: "Check Understanding",
                      bundle: L10n.bundle, locale: L10n.locale)
    }

    private func option(_ label: String, index: Int) -> some View {
        let selected = draft.selection == index
        let badge = index >= 0 ? String(UnicodeScalar(65 + index) ?? "?") : "?"
        return Button {
            draft.selection = index
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: DesignTokens.spacing8) {
                Text(verbatim: badge)
                    .font(.footnote.monospaced().weight(.semibold))
                    .foregroundStyle(selected ? Color.white : Color.secondary)
                    .padding(.horizontal, DesignTokens.spacing8)
                    .padding(.vertical, DesignTokens.spacing4)
                    .background(selected ? DesignTokens.accent : .primary.opacity(0.07), in: .capsule)
                    .accessibilityHidden(true)
                Text(label)
                    .font(.footnote)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, DesignTokens.spacing8)
            .padding(.vertical, DesignTokens.spacing8)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(selected ? DesignTokens.accent.opacity(0.14) : .primary.opacity(0.04),
                        in: .rect(cornerRadius: DesignTokens.radiusSmall))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct LearningAnswerCard: View {
    let question: LearningState.Question

    var body: some View {
        if let answer = question.answer {
            DisclosureGroup {
                VStack(alignment: .leading, spacing: DesignTokens.spacing8) {
                    Text(question.prompt).fontWeight(.semibold)
                    Text(
                        answer.recallText.flatMap { $0.isEmpty ? nil : $0 }
                            ?? answer.option.flatMap { optionLabel($0) }
                            ?? String(localized: "learn.unknown", defaultValue: "I don't know yet",
                                      bundle: L10n.bundle, locale: L10n.locale)
                    )
                    Text(String(localized: "learn.confidence", defaultValue: "Confidence: \(answer.confidence)%",
                                bundle: L10n.bundle, locale: L10n.locale))
                    if !answer.reasoning.isEmpty {
                        Text(answer.reasoning)
                    }
                    if let correct = question.correctOption.flatMap({ optionLabel($0) }) {
                        Text(String(localized: "learn.correctOption", defaultValue: "Answer: \(correct)",
                                    bundle: L10n.bundle, locale: L10n.locale))
                            .fontWeight(.semibold)
                    }
                    if let explanation = question.feedback ?? question.explanation {
                        Text(explanation)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, DesignTokens.spacing8)
            } label: {
                let correct = question
                    .outcome == "correct" || (answer.option != nil && answer.option == question.correctOption)
                Label(
                    question.recall == true && question.outcome == nil
                        ? String(localized: "learn.recall.pending", defaultValue: "Answer submitted",
                                 bundle: L10n.bundle, locale: L10n.locale)
                        : correct ? String(localized: "learn.correct", defaultValue: "Correct",
                                           bundle: L10n.bundle, locale: L10n.locale)
                        : String(localized: "learn.revisit", defaultValue: "Needs Review",
                                 bundle: L10n.bundle, locale: L10n.locale),
                    systemImage: correct ? "checkmark.circle" : "arrow.counterclockwise.circle"
                )
            }
            .padding(DesignTokens.spacing12)
            .background(DesignTokens.surface, in: .rect(cornerRadius: DesignTokens.radiusMedium))
        }
    }

    private func optionLabel(_ index: Int) -> String? {
        question.options.indices.contains(index) ? question.options[index] : nil
    }
}

struct LearningPlanView: View {
    let plan: LearningState.Plan
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(plan.topics.indices, id: \.self) { index in
                Label {
                    Text(plan.topics[index])
                } icon: {
                    Image(systemName: index < plan.current ? "checkmark.circle.fill" : index == plan
                        .current ? "circle.inset.filled" : "circle")
                }
                .accessibilityAddTraits(index == plan.current ? .isSelected : [])
            }
            .navigationTitle(String(localized: "learn.plan", defaultValue: "Learning Plan",
                                    bundle: L10n.bundle, locale: L10n.locale))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(
                        localized: "common.close", defaultValue: "Close",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) { dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 320)
        #endif
    }
}

struct LearnFollowUpSheetSize: ViewModifier {
    func body(content: Content) -> some View {
        #if os(macOS)
        content.frame(minWidth: 480, minHeight: 440)
        #else
        content.frame(minHeight: 440)
        #endif
    }
}

private struct CappedHeightLayout: Layout {
    let maxHeight: CGFloat?
    var clampResult = true

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        let constrained = constrainedProposal(proposal)
        let size = subview.sizeThatFits(constrained)
        let width = proposal.width.map { min(size.width, $0) } ?? size.width
        if clampResult, let maxHeight {
            return CGSize(width: width, height: min(size.height, maxHeight))
        }
        return CGSize(width: width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        subview.place(
            at: CGPoint(x: bounds.minX, y: bounds.minY),
            anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: bounds.height)
        )
    }

    private func constrainedProposal(_ proposal: ProposedViewSize) -> ProposedViewSize {
        guard let maxHeight else { return proposal }
        let height = proposal.height.map { min($0, maxHeight) } ?? maxHeight
        return ProposedViewSize(width: proposal.width, height: height)
    }
}

private struct FittingScrollLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        let ideal = subview.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        let width = proposal.width.map { min(ideal.width, $0) } ?? ideal.width
        guard let proposedHeight = proposal.height else {
            return CGSize(width: width, height: ideal.height)
        }
        return CGSize(width: width, height: min(ideal.height, proposedHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        subview.place(
            at: CGPoint(x: bounds.minX, y: bounds.minY),
            anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: bounds.height)
        )
    }
}
