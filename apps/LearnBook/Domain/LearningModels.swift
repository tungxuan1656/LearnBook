import Foundation

nonisolated enum StudySessionKind: String, Codable, Sendable {
    case chat
    case learn
    case followUp
    case practice
}

nonisolated struct LearnAnswer: Codable, Equatable, Sendable {
    let questionId: String
    let option: Int?
    let confidence: Int
    let reasoning: String
    let recallText: String?

    init(questionId: String, option: Int?, confidence: Int, reasoning: String, recallText: String? = nil) {
        self.questionId = questionId
        self.option = option
        self.confidence = confidence
        self.reasoning = reasoning
        self.recallText = recallText
    }

    var enginePayload: [String: Any] {
        var payload: [String: Any] = [
            "questionId": questionId,
            "option": option.map { $0 as Any } ?? NSNull(),
            "confidence": confidence,
            "reasoning": reasoning, // swiftlint:disable:this trailing_comma
        ]
        payload["recallText"] = recallText
        return payload
    }
}

nonisolated enum LearnPlanDecision: String, Equatable, Sendable {
    case approve, cancel, revise
}

nonisolated struct LearningState: Codable, Equatable, Sendable {
    struct Plan: Codable, Equatable, Sendable {
        let topics: [String]
        let current: Int
    }

    struct Answer: Codable, Equatable, Sendable {
        let option: Int?
        let confidence: Int
        let reasoning: String
        var recallText: String?
    }

    struct Assessment: Codable, Equatable, Sendable {
        let demonstratedKnowledge: [String]
        let gaps: [String]
        let uncertainty: [String]
    }

    struct Diagnostic: Codable, Equatable, Sendable {
        let status: String
        let assessment: Assessment?
    }

    struct Topic: Codable, Equatable, Identifiable, Sendable {
        let id: String
        let title: String
        let objective: String
        let prerequisiteIds: [String]
        let status: String?
    }

    struct Revision: Codable, Equatable, Sendable {
        let revision: Int
        let topics: [Topic]
    }

    struct Teaching: Codable, Equatable, Sendable {
        let diagnostic: Diagnostic
        let pendingPlan: Revision?
        let approvedPlan: Revision?
        let activeTopicId: String?
        var revisionRequested: Bool?
    }

    enum Stage: String, Codable, Sendable {
        case probe, prediction, check
    }

    struct Question: Codable, Equatable, Identifiable, Sendable {
        let id: String
        let stage: Stage?
        let prompt: String
        let options: [String]
        let answer: Answer?
        let correctOption: Int?
        let explanation: String?
        var recall: Bool?
        var feedback: String?
        var outcome: String?
    }

    let started: Bool
    let plan: Plan?
    let questions: [Question]
    var teaching: Teaching?

    var pendingQuestion: Question? {
        guard let question = questions.last, question.answer == nil else { return nil }
        return question
    }
}

nonisolated struct LearnFollowUpReference: Codable, Equatable, Sendable {
    let sessionId: Int
    let entryId: Int
}

nonisolated enum StudyTurnMode: Sendable {
    case chat
    case learn(LearnAnswer?, requestId: String, knowledgeIds: [String] = [])
    case learnPlan(LearnPlanDecision, revision: Int, instruction: String?, requestId: String)
    case followUp
    case practice(PracticeAction, PracticeFence, requestId: String, knowledgeIds: [String] = [])

    var kind: StudySessionKind {
        // swiftlint:disable switch_case_alignment
        switch self {
            case .chat: .chat
            case .learn, .learnPlan: .learn
            case .followUp: .followUp
            case .practice: .practice
        }
        // swiftlint:enable switch_case_alignment
    }

    func apply(to params: inout [String: Any]) {
        params["kind"] = kind.rawValue
        if case let .learn(answer, requestId, knowledgeIds) = self {
            if !knowledgeIds.isEmpty {
                params["knowledgeIds"] = knowledgeIds
            }
            params["requestId"] = requestId
            params["learnAnswer"] = answer?.enginePayload
        } else if case let .learnPlan(decision, revision, instruction, requestId) = self {
            params["requestId"] = requestId
            var decisionPayload: [String: Any] = ["type": decision.rawValue, "revision": revision]
            decisionPayload["instruction"] = instruction
            params["learnPlanDecision"] = decisionPayload
        } else if case let .practice(action, fence, requestId, knowledgeIds) = self {
            if !knowledgeIds.isEmpty {
                params["knowledgeIds"] = knowledgeIds
            }
            params["requestId"] = requestId
            params["practiceAction"] = action.enginePayload.merging(fence.enginePayload) { current, _ in current }
        }
    }
}
