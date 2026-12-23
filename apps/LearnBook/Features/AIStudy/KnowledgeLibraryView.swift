import SwiftUI

nonisolated struct KnowledgeRecord: Codable, Equatable, Identifiable, Sendable {
    nonisolated enum LinkType: String, Codable, Sendable {
        case related
        case prerequisite
    }

    nonisolated struct Link: Codable, Equatable, Sendable {
        let type: LinkType
        let targetId: String
    }

    let id: String
    let origin: LearnFollowUpReference
    let label: String
    let summary: String
    let link: Link?
    let unavailable: Bool?
    let sources: [StudySourceReference]?
    var sourceTitle: String?
    var sourceCreatedAt: Double?
}

struct KnowledgeLibraryView: View {
    let records: [KnowledgeRecord]
    let onOpenSource: (KnowledgeRecord) -> Void
    let onRemove: (String) -> Void

    @State private var pendingRemoval: KnowledgeRecord?

    var body: some View {
        Group {
            if records.isEmpty {
                ContentUnavailableView(
                    String(localized: "knowledge.empty", defaultValue: "No saved knowledge yet",
                           bundle: L10n.bundle, locale: L10n.locale),
                    systemImage: "books.vertical"
                )
            } else {
                ScrollViewReader { proxy in
                    List(records) { record in
                        recordRow(record) { targetId in
                            proxy.scrollTo(targetId, anchor: .top)
                        }
                        .id(record.id)
                    }
                }
            }
        }
        .navigationTitle(String(localized: "knowledge.library", defaultValue: "Knowledge Library",
                                bundle: L10n.bundle, locale: L10n.locale))
        .alert(
            String(localized: "knowledge.removeTitle", defaultValue: "Delete saved knowledge?",
                   bundle: L10n.bundle, locale: L10n.locale),
            isPresented: Binding(
                get: { pendingRemoval != nil },
                set: {
                    if !$0 {
                        pendingRemoval = nil
                    }
                }
            ),
            presenting: pendingRemoval
        ) { record in
            Button(String(
                localized: "common.delete", defaultValue: "Delete",
                bundle: L10n.bundle, locale: L10n.locale
            ), role: .destructive) {
                onRemove(record.id)
            }
            Button(String(
                localized: "common.cancel", defaultValue: "Cancel",
                bundle: L10n.bundle, locale: L10n.locale
            ), role: .cancel) {}
        } message: { record in
            Text(record.label)
        }
    }

    private func recordRow(_ record: KnowledgeRecord, openRelated: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacing8) {
            Text(record.label)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(record.summary)
            if record.unavailable == true {
                Label(
                    String(
                        localized: "knowledge.sourceUnavailable",
                        defaultValue: "Source cannot be reused in this session",
                        bundle: L10n.bundle, locale: L10n.locale
                    ),
                    systemImage: "exclamationmark.circle"
                )
                .foregroundStyle(.secondary)
            }
            Button(
                String(localized: "knowledge.openSource", defaultValue: "View Source",
                       bundle: L10n.bundle, locale: L10n.locale),
                systemImage: "doc.text"
            ) {
                onOpenSource(record)
            }
            if let link = record.link, let target = records.first(where: { $0.id == link.targetId }) {
                Button {
                    openRelated(target.id)
                } label: {
                    if link.type == .prerequisite {
                        Text(String(
                            localized: "knowledge.prerequisiteRecord", defaultValue: "Prerequisite: \(target.label)",
                            bundle: L10n.bundle, locale: L10n.locale
                        ))
                    } else {
                        Text(String(localized: "knowledge.relatedRecord", defaultValue: "Related: \(target.label)",
                                    bundle: L10n.bundle, locale: L10n.locale))
                    }
                }
            }
            Button(String(
                localized: "common.delete", defaultValue: "Delete",
                bundle: L10n.bundle, locale: L10n.locale
            ), systemImage: "trash", role: .destructive) {
                pendingRemoval = record
            }
        }
        .font(.subheadline)
        .buttonStyle(.borderless)
    }
}
