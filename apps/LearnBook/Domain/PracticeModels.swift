import Foundation

nonisolated struct PracticeState: Codable, Equatable, Sendable {
    struct Pending: Codable, Equatable, Sendable {
        let type: String
    }

    struct Attempt: Codable, Equatable, Sendable {
        let answer: String
        let feedback: String?
    }

    struct Conclusion: Codable, Equatable, Sendable {
        let outcome: String
        let feedback: String
        let solution: String
        let entryId: Int?
    }

    struct Exercise: Codable, Equatable, Identifiable, Sendable {
        let id: String
        let problem: String
        let hints: [String]
        let attempts: [Attempt]
        let draft: String?
        let conclusion: Conclusion?
    }

    struct Seed: Codable, Equatable, Sendable {
        let sessionId: Int
        let entryId: Int
        let excerpt: String
    }

    let revision: Int
    let seed: Seed?
    let topic: String?
    let pending: Pending?
    let exercises: [Exercise]

    var fence: PracticeFence {
        PracticeFence(revision: revision, exerciseId: exercises.last?.id)
    }
}

nonisolated struct PracticeFence: Equatable, Sendable {
    let revision: Int
    let exerciseId: String?

    var enginePayload: [String: Any] {
        var payload: [String: Any] = ["revision": revision]
        payload["exerciseId"] = exerciseId
        return payload
    }
}

nonisolated enum PracticeAction: Equatable, Sendable {
    case start(String), startLesson, hint, submit(String), conclude, next, retry

    var enginePayload: [String: Any] {
        // swiftlint:disable switch_case_alignment
        switch self {
            case let .start(topic): ["type": "start", "topic": topic]
            case .startLesson: ["type": "startLesson"]
            case .hint: ["type": "hint"]
            case let .submit(answer): ["type": "submit", "answer": answer]
            case .conclude: ["type": "conclude"]
            case .next: ["type": "next"]
            case .retry: ["type": "retry"]
        }
        // swiftlint:enable switch_case_alignment
    }
}
