import SwiftUI

extension AIStudyTranscriptListView {
    func toolGroup(_ items: [StudyTranscriptItem]) -> some View {
        var seen = Set<String>()
        let sources = items.flatMap(\.sources).filter { seen.insert($0.id).inserted }
        return VStack(alignment: .leading, spacing: 6) {
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(items) { toolTranscriptRow($0, showsSources: false) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } label: {
                Label {
                    Text(String(localized: "ai.tool.activity", defaultValue: "Tool activity (\(items.count))",
                                bundle: L10n.bundle, locale: L10n.locale))
                } icon: {
                    Image(systemName: items
                        .contains(where: \.isError) ? "exclamationmark.circle" : "wrench.and.screwdriver")
                }
                .font(.caption.weight(.medium))
            }
            if !sources.isEmpty {
                sourceChipsStrip(for: sources, alignment: .leading)
            }
        }
    }

    func toolTranscriptRow(_ item: StudyTranscriptItem, showsSources: Bool = true) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: item.isError ? "exclamationmark.circle" : "wrench.and.screwdriver")
                    .font(.caption2)
                    .foregroundStyle(item.isError ? .red : .secondary)
                Text(toolLabel(name: item.toolName, isError: item.isError))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.secondary.opacity(0.08), in: Capsule())

            if showsSources, !item.isError, !item.sources.isEmpty {
                sourceChipsStrip(for: item.sources, alignment: .leading)
            }
        }
    }

    private func toolLabel(name: String?, isError: Bool) -> String {
        // swiftlint:disable switch_case_alignment
        let base: String = switch name {
            case "book_outline": String(localized: "ai.tool.outline", defaultValue: "Checked table of contents",
                                        bundle: L10n.bundle, locale: L10n.locale)
            case "book_read": String(localized: "ai.tool.read", defaultValue: "Read book content",
                                     bundle: L10n.bundle, locale: L10n.locale)
            case "book_search": String(localized: "ai.tool.search", defaultValue: "Searched book",
                                       bundle: L10n.bundle, locale: L10n.locale)
            case "codemode": String(localized: "ai.tool.codemode", defaultValue: "Ran code synthesis",
                                    bundle: L10n.bundle, locale: L10n.locale)
            case "learn_ask_question": String(localized: "learn.check", defaultValue: "Check Understanding",
                                              bundle: L10n.bundle, locale: L10n.locale)
            case "learn_set_plan": String(localized: "learn.plan", defaultValue: "Learning Plan",
                                          bundle: L10n.bundle, locale: L10n.locale)
            case "study_present_quiz": String(localized: "ai.tool.quiz", defaultValue: "Created review quiz",
                                              bundle: L10n.bundle, locale: L10n.locale)
            case "study_propose_lesson":
                String(localized: "ai.tool.lessonProposal", defaultValue: "Proposed a study lesson",
                       bundle: L10n.bundle, locale: L10n.locale)
            default: name ?? "tool"
        }
        // swiftlint:enable switch_case_alignment
        if isError {
            let blocked = String(
                localized: "ai.tool.blocked", defaultValue: "restricted",
                bundle: L10n.bundle, locale: L10n.locale
            )
            return "\(base) (\(blocked))"
        }
        return base
    }
}
