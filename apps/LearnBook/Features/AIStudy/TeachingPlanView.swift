import SwiftUI

struct TeachingPlanView: View {
    let teaching: LearningState.Teaching
    let canSubmit: Bool
    let submit: (LearnPlanDecision, Int, String?) -> Void

    @State private var instruction = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let assessment = teaching.diagnostic.assessment {
                    assessmentSection(assessment)
                }
                if let plan = teaching.pendingPlan ?? teaching.approvedPlan {
                    Section(String(
                        localized: "learn.plan", defaultValue: "Learning Plan",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) {
                        ForEach(plan.topics) { topic in
                            topicRow(topic, plan: plan)
                        }
                    }
                }
                if let pending = teaching.pendingPlan {
                    decisionSection(pending.revision)
                }
            }
            .navigationTitle(String(localized: "learn.plan", defaultValue: "Learning Plan",
                                    bundle: L10n.bundle, locale: L10n.locale))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(
                        localized: "common.close", defaultValue: "Close",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) { dismiss() }
                }
            }
        }
        .modifier(LearnFollowUpSheetSize())
    }

    private func assessmentSection(_ assessment: LearningState.Assessment) -> some View {
        Section(String(
            localized: "learn.assessment", defaultValue: "Diagnostic Assessment",
            bundle: L10n.bundle, locale: L10n.locale
        )) {
            observations(
                String(localized: "learn.assessment.known", defaultValue: "Known",
                       bundle: L10n.bundle, locale: L10n.locale),
                assessment.demonstratedKnowledge
            )
            observations(String(localized: "learn.assessment.gaps", defaultValue: "Needs work",
                                bundle: L10n.bundle, locale: L10n.locale), assessment.gaps)
            observations(
                String(localized: "learn.assessment.uncertain", defaultValue: "Uncertain",
                       bundle: L10n.bundle, locale: L10n.locale),
                assessment.uncertainty
            )
        }
    }

    @ViewBuilder
    private func observations(_ title: String, _ items: [String]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading) {
                Text(title).font(.headline)
                Text(items.joined(separator: "\n"))
            }
        }
    }

    private func topicRow(_ topic: LearningState.Topic, plan: LearningState.Revision) -> some View {
        let prerequisites = topic.prerequisiteIds.compactMap { id in plan.topics.first { $0.id == id }?.title }
        return VStack(alignment: .leading, spacing: DesignTokens.spacing4) {
            Label(topic.title, systemImage: topic.status == "completed" ? "checkmark.circle" : "circle")
                .font(.headline)
            Text(topic.objective)
            if !prerequisites.isEmpty {
                Text(String(
                    localized: "learn.prerequisites",
                    defaultValue: "Prerequisites: \(prerequisites.joined(separator: ", "))",
                    bundle: L10n.bundle, locale: L10n.locale
                ))
                .foregroundStyle(.secondary)
            }
        }
        .accessibilityAddTraits(teaching.pendingPlan == nil && teaching.activeTopicId == topic.id ? .isSelected : [])
    }

    private func decisionSection(_ revision: Int) -> some View {
        Section {
            if teaching.revisionRequested == true {
                Text(String(
                    localized: "learn.plan.revisionPending",
                    defaultValue: """
                    Waiting for revised plan. If the turn was interrupted, close the plan and choose Retry.
                    """,
                    bundle: L10n.bundle, locale: L10n.locale
                ))
            } else {
                Button(String(
                    localized: "learn.plan.approve", defaultValue: "Approve & Start",
                    bundle: L10n.bundle, locale: L10n.locale
                )) {
                    send(.approve, revision: revision)
                }
                TextField(
                    String(localized: "learn.plan.change", defaultValue: "What would you like to change?",
                           bundle: L10n.bundle, locale: L10n.locale),
                    text: $instruction,
                    axis: .vertical
                )
                Button(String(
                    localized: "learn.plan.revise", defaultValue: "Request Plan Revision",
                    bundle: L10n.bundle, locale: L10n.locale
                )) {
                    send(.revise, revision: revision, instruction: instruction)
                }
                .disabled(instruction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || instruction.utf16
                    .count > 2000)
            }
            Button(String(
                localized: "learn.plan.cancel", defaultValue: "Discard Proposal",
                bundle: L10n.bundle, locale: L10n.locale
            ), role: .cancel) {
                send(.cancel, revision: revision)
            }
        }
        .disabled(!canSubmit)
    }

    private func send(_ decision: LearnPlanDecision, revision: Int, instruction: String? = nil) {
        dismiss()
        submit(decision, revision, instruction)
    }
}
