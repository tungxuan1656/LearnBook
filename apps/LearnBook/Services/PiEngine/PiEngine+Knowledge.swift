import Foundation

nonisolated enum KnowledgeAction: Sendable {
    case list([TurnBookContext])
    case suggest(String, [TurnBookContext])
    case save(
        LearnFollowUpReference,
        label: String,
        summary: String,
        link: KnowledgeRecord.Link?,
        contexts: [TurnBookContext]
    )
    case remove(String)
}

extension StudyEngineControlling {
    func knowledge(_: KnowledgeAction) async throws -> [KnowledgeRecord] {
        throw URLError(.unsupportedURL)
    }
}

extension PiEngineCoordinator {
    func knowledge(_ action: KnowledgeAction) async throws -> [KnowledgeRecord] {
        try await resolveOrCreateEngine().knowledge(action)
    }
}

extension PiEngine {
    func knowledge(_ action: KnowledgeAction) async throws -> [KnowledgeRecord] {
        let raw: Any?
        // swiftlint:disable switch_case_alignment trailing_comma
        switch action {
            case let .list(contexts):
                raw = try await sendCommand("knowledge.list", params: ["books": Self.turnBooksPayload(contexts)])
            case let .suggest(goal, contexts):
                raw = try await sendCommand(
                    "knowledge.suggest",
                    params: ["goal": goal, "books": Self.turnBooksPayload(contexts)]
                )
            case let .save(origin, label, summary, link, contexts):
                var params: [String: Any] = [
                    "origin": ["sessionId": origin.sessionId, "entryId": origin.entryId],
                    "label": label,
                    "summary": summary,
                    "books": Self.turnBooksPayload(contexts),
                ]
                if let link {
                    params["link"] = ["type": link.type.rawValue, "targetId": link.targetId]
                }
                _ = try await sendCommand("knowledge.save", params: params)
                return []
            case let .remove(id):
                _ = try await sendCommand("knowledge.remove", params: ["id": id])
                return []
        }
        // swiftlint:enable switch_case_alignment trailing_comma
        guard let raw else { throw URLError(.badServerResponse) }
        let data = try JSONSerialization.data(withJSONObject: raw)
        return try JSONDecoder().decode([KnowledgeRecord].self, from: data)
    }
}
