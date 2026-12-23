import SwiftUI

struct KnowledgeSaveDraft: Identifiable {
    let origin: LearnFollowUpReference
    let excerpt: String
    var id: Int {
        origin.entryId
    }
}

struct KnowledgeManagementView: View {
    let viewModel: AIStudyViewModel
    var draft: KnowledgeSaveDraft?
    var onOpenSource: ((StudySourcePeekRequest) -> Void)?

    @Environment(\.dismiss) private var dismiss
    @State private var records: [KnowledgeRecord] = []
    @State private var originText: String?
    @State private var originSources: [StudySourceReference] = []
    @State private var label = ""
    @State private var summary = ""
    @State private var targetId: String?
    @State private var linkType: KnowledgeRecord.LinkType = .related
    @State private var isWorking = true
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Group {
                if let draft {
                    reviewForm(draft)
                } else {
                    KnowledgeLibraryView(records: records) { record in
                        Task { await open(record) }
                    } onRemove: { id in
                        Task { await remove(id) }
                    }
                }
            }
            .disabled(isWorking)
            .overlay {
                if isWorking {
                    ProgressView()
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(
                        localized: "common.close", defaultValue: "Close",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) { dismiss() }
                }
            }
            .navigationDestination(isPresented: Binding(
                get: { originText != nil }, set: {
                    if !$0 {
                        originText = nil
                    }
                }
            )) {
                if let originText {
                    ScrollView {
                        VStack(alignment: .leading, spacing: DesignTokens.spacing12) {
                            Text(originText).textSelection(.enabled)
                            if let onOpenSource {
                                ForEach(originSources) { source in
                                    if let request = viewModel.resolveSourceJump(for: source) {
                                        Button(String(
                                            localized: "knowledge.openSource", defaultValue: "View Source",
                                            bundle: L10n.bundle, locale: L10n.locale
                                        )) {
                                            dismiss()
                                            onOpenSource(request)
                                        }
                                    }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(DesignTokens.sidePadding)
                    }
                    .navigationTitle(String(localized: "knowledge.openSource", defaultValue: "View Source",
                                            bundle: L10n.bundle, locale: L10n.locale))
                }
            }
        }
        .modifier(LearnFollowUpSheetSize())
        .task {
            summary = draft.map { String($0.excerpt.prefix(250)) } ?? ""
            await perform { records = try await viewModel.coordinator.knowledge(.list(viewModel.makeTurnContexts())) }
        }
        .alert(String(localized: "knowledge.error", defaultValue: "Unable to update knowledge",
                      bundle: L10n.bundle, locale: L10n.locale), isPresented: Binding(
                get: { error != nil }, set: {
                    if !$0 {
                        error = nil
                    }
                }
            )) {
                Button(String(
                    localized: "common.close", defaultValue: "Close",
                    bundle: L10n.bundle, locale: L10n.locale
                )) { error = nil }
        } message: {
            Text(error ?? "")
        }
    }

    private func reviewForm(_ draft: KnowledgeSaveDraft) -> some View {
        Form {
            Section(String(
                localized: "knowledge.openSource", defaultValue: "View Source",
                bundle: L10n.bundle, locale: L10n.locale
            )) {
                Text(draft.excerpt).lineLimit(8)
            }
            Section {
                TextField(String(localized: "knowledge.label", defaultValue: "Concept",
                                 bundle: L10n.bundle, locale: L10n.locale), text: $label)
                TextField(
                    String(localized: "knowledge.summary", defaultValue: "Short Summary",
                           bundle: L10n.bundle, locale: L10n.locale),
                    text: $summary,
                    axis: .vertical
                )
            }
            Section {
                Picker(String(
                    localized: "knowledge.link", defaultValue: "Link",
                    bundle: L10n.bundle, locale: L10n.locale
                ), selection: $targetId) {
                    Text(String(localized: "knowledge.noLink", defaultValue: "No link",
                                bundle: L10n.bundle, locale: L10n.locale)).tag(String?.none)
                    ForEach(records.filter { $0.unavailable != true }) { record in
                        Text(record.label).tag(Optional(record.id))
                    }
                }
                if targetId != nil {
                    Picker(
                        String(localized: "knowledge.linkType", defaultValue: "Link Type",
                               bundle: L10n.bundle, locale: L10n.locale),
                        selection: $linkType
                    ) {
                        Text(String(localized: "knowledge.related", defaultValue: "Related",
                                    bundle: L10n.bundle, locale: L10n.locale))
                            .tag(KnowledgeRecord.LinkType.related)
                        Text(String(localized: "knowledge.prerequisite", defaultValue: "Prerequisite",
                                    bundle: L10n.bundle, locale: L10n.locale))
                            .tag(KnowledgeRecord.LinkType.prerequisite)
                    }
                }
            }
            Button(String(
                localized: "knowledge.save", defaultValue: "Save Knowledge",
                bundle: L10n.bundle, locale: L10n.locale
            )) {
                Task { await save(draft.origin) }
            }
            .disabled(clean(label).isEmpty || clean(summary).isEmpty)
        }
        .navigationTitle(String(localized: "knowledge.save", defaultValue: "Save Knowledge",
                                bundle: L10n.bundle, locale: L10n.locale))
    }

    private func open(_ record: KnowledgeRecord) async {
        await perform {
            let origin = record.origin
            let snapshot = try await viewModel.coordinator.transcript(
                sessionId: origin.sessionId, limit: 1, beforeEntryId: origin.entryId + 1
            )
            if let entry = snapshot.items.first(where: { $0.id == origin.entryId }) {
                originSources = record.sources ?? entry.sources
                originText = entry.text
            } else if let result = snapshot.session?.practice?.exercises.compactMap(\.conclusion)
                .first(where: { $0.entryId == origin.entryId })
            { // swiftlint:disable:this opening_brace
                originSources = record.sources ?? []
                originText = result.feedback + "\n\n" + result.solution
            } else {
                throw URLError(.resourceUnavailable)
            }
        }
    }

    private func save(_ origin: LearnFollowUpReference) async {
        await perform {
            guard viewModel.selectedSessionId == origin.sessionId, !viewModel.isSelectedSessionReadOnly else {
                throw URLError(.resourceUnavailable)
            }
            let link = targetId.map { KnowledgeRecord.Link(type: linkType, targetId: $0) }
            _ = try await viewModel.coordinator.knowledge(.save(
                origin,
                label: clean(label),
                summary: clean(summary),
                link: link,
                contexts: viewModel.makeTurnContexts()
            ))
            dismiss()
        }
    }

    private func remove(_ id: String) async {
        await perform {
            _ = try await viewModel.coordinator.knowledge(.remove(id))
            records = try await viewModel.coordinator.knowledge(.list(viewModel.makeTurnContexts()))
        }
    }

    private func perform(_ work: () async throws -> Void) async {
        isWorking = true
        defer { isWorking = false }
        do {
            _ = try await viewModel.coordinator.ensureStarted(providers: viewModel.settingsStore.allProviders())
            try await work()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func clean(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
