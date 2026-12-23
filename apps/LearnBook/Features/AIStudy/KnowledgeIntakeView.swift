import SwiftUI

struct KnowledgeIntake: Equatable {
    let ids: [String]
    let sessionId: Int?
    let attachmentSignature: String
    let contexts: [TurnBookContext]
    let destination: String

    func matches(_ viewModel: AIStudyViewModel) -> Bool {
        (sessionId == viewModel
            .selectedSessionId || (sessionId == nil && viewModel.selectedSession?.learning?.started == false)) &&
            attachmentSignature == viewModel.currentAttachmentSignature && contexts == viewModel.makeTurnContexts()
    }
}

struct KnowledgeIntakeView: View {
    let records: [KnowledgeRecord]
    let destination: String
    let onSend: ([String]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var selected: Set<String> = []

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(records) { record in
                        Toggle(isOn: selection(for: record.id)) {
                            VStack(alignment: .leading, spacing: DesignTokens.spacing4) {
                                Text(record.label).font(.headline)
                                Text(record.summary)
                                if let sourceTitle = record.sourceTitle, !sourceTitle.isEmpty {
                                    Text(String(
                                        localized: "knowledge.sourceTitle",
                                        defaultValue: "Source: \(Self.sourceLabel(sourceTitle, for: record, among: records))",
                                        bundle: L10n.bundle, locale: L10n.locale
                                    ))
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                } header: {
                    Text(String(localized: "knowledge.sendTo", defaultValue: "Destination: \(destination)",
                                bundle: L10n.bundle, locale: L10n.locale))
                        .textCase(nil)
                }
                Section {
                    Button(String(
                        localized: "knowledge.sendSelected", defaultValue: "Send Selected",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) {
                        send(records.filter { selected.contains($0.id) }.map(\.id))
                    }
                    .disabled(selected.isEmpty)
                    Button(String(
                        localized: "knowledge.skip", defaultValue: "Continue Without Knowledge",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) {
                        send([])
                    }
                }
            }
            .navigationTitle(String(localized: "knowledge.suggestions", defaultValue: "Related Knowledge",
                                    bundle: L10n.bundle, locale: L10n.locale))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(
                        localized: "common.cancel", defaultValue: "Cancel",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) { dismiss() }
                }
            }
        }
        .modifier(LearnFollowUpSheetSize())
    }

    static func sourceLabel(_ title: String, for record: KnowledgeRecord, among records: [KnowledgeRecord]) -> String {
        let sameTitle = records.filter { $0.sourceTitle == title }
        let sessionId = record.origin.sessionId
        guard sameTitle.contains(where: { $0.origin.sessionId != sessionId }) else { return title }
        let date = sourceDate(record)
        let label = date.map { "\(title) · \($0)" } ?? title
        let collisions = Set(sameTitle.filter { sourceDate($0) == date }.map(\.origin.sessionId)).sorted()
        guard collisions.count > 1, let index = collisions.firstIndex(of: sessionId) else { return label }
        return String(localized: "knowledge.sourceOrdinal", defaultValue: "\(label) · Session \(index + 1)",
                      bundle: L10n.bundle, locale: L10n.locale)
    }

    private static func sourceDate(_ record: KnowledgeRecord) -> String? {
        record.sourceCreatedAt.map {
            Date(timeIntervalSince1970: $0 / 1000)
                .formatted(Date.FormatStyle(date: .abbreviated, time: .standard).locale(L10n.locale))
        }
    }

    private func selection(for id: String) -> Binding<Bool> {
        Binding(get: { selected.contains(id) }, set: { enabled in
            if enabled {
                selected.insert(id)
            } else {
                selected.remove(id)
            }
        })
    }

    private func send(_ ids: [String]) {
        dismiss()
        onSend(ids)
    }
}

struct KnowledgeReview: Identifiable {
    let id = UUID()
    let records: [KnowledgeRecord]
    let destination: String
    let onSend: ([String]) -> Void
}

extension AIStudyViewModel {
    func isReviewedDestinationCurrent(_ action: PendingAISendAction, provider: AIProviderConfig) -> Bool {
        let destination = provider.studyReuseDestination
        if let intake = action.knowledge, !intake.matches(self) || intake.destination != destination {
            errorMessage = String(
                localized: "knowledge.reviewAgain",
                defaultValue: "The session or destination changed. Please review your knowledge selection again.",
                bundle: L10n.bundle, locale: L10n.locale
            )
            return false
        }
        if case let .practice(_, _, reviewedDestination?, _) = action {
            guard reviewedDestination == destination else {
                errorMessage = String(
                    localized: "practice.reviewAgain",
                    defaultValue: "The destination changed. Please review again before sending.",
                    bundle: L10n.bundle, locale: L10n.locale
                )
                return false
            }
        }
        return true
    }

    func reviewKnowledge(goal: String, send: @escaping (KnowledgeIntake?) -> Void) async -> KnowledgeReview? {
        guard let provider = activeProvider, let destination = provider.studyReuseDestination,
              !goal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            send(nil)
            return nil
        }
        let sessionId = selectedSessionId
        let signature = currentAttachmentSignature
        let contexts = makeTurnContexts()
        do {
            _ = try await coordinator.ensureStarted(providers: settingsStore.allProviders())
            let records = try await coordinator.knowledge(.suggest(goal, contexts))
            guard sessionId == selectedSessionId, signature == currentAttachmentSignature else { return nil }
            guard !records.isEmpty else {
                send(nil)
                return nil
            }
            return KnowledgeReview(records: records, destination: provider.finalChatCompletionsURLString) { ids in
                send(ids.isEmpty ? nil : KnowledgeIntake(
                    ids: ids, sessionId: sessionId, attachmentSignature: signature, contexts: contexts,
                    destination: destination
                ))
            }
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }
}
