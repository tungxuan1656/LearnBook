// swiftlint:disable switch_case_alignment
import Foundation

nonisolated struct StudyQuizQuestion: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let question: String
    let options: [String]
    let correctIndex: Int
    let explanation: String
    let citation: String?
}

nonisolated struct StudyQuizPresentation: Codable, Equatable, Identifiable, Sendable {
    let sessionId: Int
    let bookKey: String
    let quizId: String
    let questions: [StudyQuizQuestion]

    init(sessionId: Int, bookKey: String = "", quizId: String, questions: [StudyQuizQuestion]) {
        self.sessionId = sessionId
        self.bookKey = bookKey
        self.quizId = quizId
        self.questions = questions
    }

    var id: String {
        "\(sessionId)::\(quizId)"
    }

    func matchesReplay(_ other: StudyQuizPresentation) -> Bool {
        sessionId == other.sessionId && quizId == other.quizId && questions == other.questions
    }
}

nonisolated struct StudyLessonProposalStep: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let title: String
    let checkQuestion: String
    let rationale: String
    let unitIndex: Int?
}

nonisolated struct StudyLessonProposalPractice: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let prompt: String
    let rationale: String
    let unitIndex: Int?
}

/// Replay-idempotent guided study proposal emitted by `study_propose_lesson` and owned by `sessionId`.
nonisolated struct StudyLessonProposal: Codable, Equatable, Identifiable, Sendable {
    let sessionId: Int
    let proposalId: String
    let bookKey: String
    let importId: String
    let goal: String
    let steps: [StudyLessonProposalStep]
    let practicePrompt: StudyLessonProposalPractice

    var id: String {
        "\(sessionId)::\(proposalId)"
    }

    func matchesReplay(_ other: StudyLessonProposal) -> Bool {
        sessionId == other.sessionId
            && proposalId == other.proposalId
            && bookKey == other.bookKey
            && importId == other.importId
            && goal == other.goal
            && steps == other.steps
            && practicePrompt == other.practicePrompt
    }
}

nonisolated enum StudyStepStatus: String, Codable, Equatable, Sendable {
    case pending
    case needsReview
    case understood
    case skipped
}

nonisolated enum StudyPracticeStatus: String, Codable, Equatable, Sendable {
    case due
    case needsReview
    case understood
}

nonisolated enum StudyAttemptTargetKind: String, Codable, Equatable, Sendable {
    case lessonStep
    case practiceCard
}

nonisolated enum StudyAttemptOutcome: String, Codable, Equatable, Sendable {
    case needsReview
    case understood
    case skipped
}

nonisolated struct StudyLessonStep: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let title: String
    let checkQuestion: String
    let rationale: String
    let unitIndex: Int?
    var status: StudyStepStatus
}

nonisolated struct StudyLesson: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let sourceProposalKey: String?
    let goal: String
    var steps: [StudyLessonStep]
    var currentStepIndex: Int
    let createdAt: Date
    var updatedAt: Date
}

nonisolated struct StudyPracticeCard: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let lessonId: UUID?
    let prompt: String
    let rationale: String
    let unitIndex: Int?
    var status: StudyPracticeStatus
    let createdAt: Date
    var updatedAt: Date
}

nonisolated struct StudyAttempt: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let targetKind: StudyAttemptTargetKind
    let targetId: UUID
    let learnerAnswer: String?
    let revealedBeforeAttempt: Bool
    let outcome: StudyAttemptOutcome
    let createdAt: Date
}

nonisolated struct StudyLoopSnapshot: Equatable, Sendable {
    var lessons: [StudyLesson]
    var practiceCards: [StudyPracticeCard]
    var attempts: [StudyAttempt]

    static let empty = StudyLoopSnapshot(lessons: [], practiceCards: [], attempts: [])
}

nonisolated struct StudyLoopFile: Codable, Equatable, Sendable {
    static let currentVersion = 1

    let version: Int
    let importId: UUID
    var lessons: [StudyLesson]
    var practiceCards: [StudyPracticeCard]
    var attempts: [StudyAttempt]
}

nonisolated enum StudyLessonSaveResult: Equatable, Sendable {
    case created(StudyLesson, card: StudyPracticeCard, snapshot: StudyLoopSnapshot)
    case existing(StudyLesson, snapshot: StudyLoopSnapshot)

    var lesson: StudyLesson {
        switch self {
            case let .created(lesson, _, _), let .existing(lesson, _):
                lesson
        }
    }

    var snapshot: StudyLoopSnapshot {
        switch self {
            case let .created(_, _, snapshot), let .existing(_, snapshot):
                snapshot
        }
    }
}

nonisolated enum StudyLoopStoreError: LocalizedError, Equatable, Sendable {
    case invalidSlug
    case invalidData
    case bookNotFound
    case revisionMismatch
    case itemNotFound
    case corruptSidecar
    case unsupportedVersion
    case writeFailed

    var errorDescription: String? {
        switch self {
            case .invalidSlug:
                String(localized: "studyLoop.error.invalidSlug", defaultValue: "Invalid book identifier.",
                       bundle: L10n.bundle, locale: L10n.locale)
            case .invalidData:
                String(localized: "studyLoop.error.invalidData", defaultValue: "Invalid study lesson data.",
                       bundle: L10n.bundle, locale: L10n.locale)
            case .bookNotFound:
                String(localized: "studyLoop.error.bookNotFound", defaultValue: "Book is no longer on this device.",
                       bundle: L10n.bundle, locale: L10n.locale)
            case .revisionMismatch:
                String(
                    localized: "studyLoop.error.revisionMismatch",
                    defaultValue: "This book was replaced by a new revision. Reopen the book to continue.",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .itemNotFound:
                String(localized: "studyLoop.error.itemNotFound", defaultValue: "This study item no longer exists.",
                       bundle: L10n.bundle, locale: L10n.locale)
            case .corruptSidecar:
                String(
                    localized: "studyLoop.error.corruptSidecar",
                    defaultValue: "The study data file is corrupted. The app will not overwrite it to avoid data loss.",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .unsupportedVersion:
                String(
                    localized: "studyLoop.error.unsupportedVersion",
                    defaultValue: "This study data format is not supported in this version.",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .writeFailed:
                String(localized: "studyLoop.error.writeFailed", defaultValue: "Unable to save study data.",
                       bundle: L10n.bundle, locale: L10n.locale)
        }
    }
}

extension Notification.Name {
    static let learnbookStudyLoopDidChange = Notification.Name("learnbookStudyLoopDidChange")
}

/// Four structured LearnHarness phases composed into the `guided_study` preset prompt.
/// Each phase has a bounded customization cap (`600` chars) and runs beneath native app guardrails.
nonisolated enum GuidedStudyPhase: String, Codable, CaseIterable, Sendable, Identifiable {
    static let maxCustomChars = 600

    case measure
    case plan
    case teach
    case practice

    var id: String {
        rawValue
    }

    var iconName: String {
        switch self {
            case .measure: "scope"
            case .plan: "list.number"
            case .teach: "bubble.left.and.exclamationmark.bubble.right"
            case .practice: "arrow.triangle.2.circlepath"
        }
    }

    var displayName: String {
        switch self {
            case .measure:
                String(localized: "studyLoop.phase.measure.title", defaultValue: "1. Measure",
                       bundle: L10n.bundle, locale: L10n.locale)
            case .plan:
                String(localized: "studyLoop.phase.plan.title", defaultValue: "2. Plan",
                       bundle: L10n.bundle, locale: L10n.locale)
            case .teach:
                String(localized: "studyLoop.phase.teach.title", defaultValue: "3. Teach & Repair",
                       bundle: L10n.bundle, locale: L10n.locale)
            case .practice:
                String(localized: "studyLoop.phase.practice.title", defaultValue: "4. Practice",
                       bundle: L10n.bundle, locale: L10n.locale)
        }
    }

    var summary: String {
        switch self {
            case .measure:
                String(
                    localized: "studyLoop.phase.measure.summary",
                    defaultValue: """
                    Ask for a prediction and “Why do you think so?” before explaining; always accept “Not \
                    sure”.
                    """,
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .plan:
                String(
                    localized: "studyLoop.phase.plan.summary",
                    defaultValue: """
                    Propose a 2–4 step lesson grounded in the book, skipping background you already know.
                    """,
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .teach:
                String(
                    localized: "studyLoop.phase.teach.summary",
                    defaultValue: """
                    Walk through each link in the reasoning, check understanding, and fix misconceptions \
                    before moving on.
                    """,
                    bundle: L10n.bundle, locale: L10n.locale
                )
            case .practice:
                String(
                    localized: "studyLoop.phase.practice.summary",
                    defaultValue: """
                    Create a transfer question in a new context without naming the target concept for offline \
                    recall.
                    """,
                    bundle: L10n.bundle, locale: L10n.locale
                )
        }
    }

    var promptHeader: String {
        switch self {
            case .measure: "1. Đo lường (Measure)"
            case .plan: "2. Lập lộ trình (Plan)"
            case .teach: "3. Giảng & Sửa lỗi (Teach)"
            case .practice: "4. Ôn luyện vận dụng (Practice)"
        }
    }

    var defaultsKey: String {
        switch self {
            case .measure: DefaultsKeys.aiGuidedPhaseMeasure
            case .plan: DefaultsKeys.aiGuidedPhasePlan
            case .teach: DefaultsKeys.aiGuidedPhaseTeach
            case .practice: DefaultsKeys.aiGuidedPhasePractice
        }
    }

    var defaultPrompt: String {
        switch self {
            case .measure:
                return """
                KHÔNG tiết lộ lời giải ngay ở lượt đầu. Đặt 1 câu hỏi dự đoán ngắn kèm “Vì sao bạn nghĩ vậy?” \
                để đo hiểu biết hiện tại (chấp nhận “Chưa chắc”).
                """
            case .plan:
                return """
                Sau khi người học trả lời hoặc chủ động xin xem, gọi study_propose_lesson với 2–4 bước kiểm tra \
                trung tính bám sát sách, lược bỏ kiến thức nền đã hiểu.
                """
            case .teach:
                return """
                Giải thích từng mắt xích lập luận một, đặt câu hỏi kiểm tra ngay bước đó và sửa hiểu nhầm trước \
                khi chuyển sang bước tiếp theo.
                """
            case .practice:
                return """
                Tạo 1 câu hỏi vận dụng trong tình huống mới không gọi tên khái niệm mục tiêu, kèm giải thích \
                bám sát nội dung sách để người học tự ôn ngoại tuyến.
                """
        }
    }

    static func composedPrompt(using provider: (GuidedStudyPhase) -> String) -> String {
        allCases
            .map { phase in "[\(phase.promptHeader)] \(provider(phase))" }
            .joined(separator: "\n")
    }
}

// swiftlint:enable switch_case_alignment
