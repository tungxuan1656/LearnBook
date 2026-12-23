import Foundation

// swiftlint:disable switch_case_alignment

/// Four fixed user-editable prompt presets stored in `UserDefaults` with per-preset reset.
/// Native Spoiler Guard and tool safety rules are always injected outside editable text.
nonisolated enum StudyPromptPresetID: String, Codable, CaseIterable, Sendable, Identifiable {
    static let maxCustomChars = 1500
    static let standardPresets: [StudyPromptPresetID] = [.qaTutor, .chapterAnalysis, .mcqQuiz]

    case qaTutor = "qa_tutor"
    case chapterAnalysis = "chapter_analysis"
    case mcqQuiz = "mcq_quiz"
    case guidedStudy = "guided_study"

    var id: String {
        rawValue
    }

    var displayName: String {
        switch self {
            case .qaTutor:
                String(localized: "ai.preset.qaTutor", defaultValue: "Q&A & Tutor",
                       bundle: L10n.bundle, locale: L10n.locale)
            case .chapterAnalysis:
                String(localized: "ai.preset.chapterAnalysis", defaultValue: "Chapter Analysis",
                       bundle: L10n.bundle, locale: L10n.locale)
            case .mcqQuiz:
                String(localized: "ai.preset.mcqQuiz", defaultValue: "Review Quiz",
                       bundle: L10n.bundle, locale: L10n.locale)
            case .guidedStudy:
                String(localized: "ai.preset.guidedStudy", defaultValue: "Guided Study",
                       bundle: L10n.bundle, locale: L10n.locale)
        }
    }

    var shortName: String {
        switch self {
            case .qaTutor:
                String(localized: "ai.preset.qaTutorShort", defaultValue: "Tutor",
                       bundle: L10n.bundle, locale: L10n.locale)
            case .chapterAnalysis:
                String(localized: "ai.preset.chapterAnalysisShort", defaultValue: "Analysis",
                       bundle: L10n.bundle, locale: L10n.locale)
            case .mcqQuiz:
                String(localized: "ai.preset.mcqQuizShort", defaultValue: "Quiz",
                       bundle: L10n.bundle, locale: L10n.locale)
            case .guidedStudy:
                String(localized: "ai.preset.guidedStudyShort", defaultValue: "Deep Study",
                       bundle: L10n.bundle, locale: L10n.locale)
        }
    }

    var defaultsKey: String {
        switch self {
            case .qaTutor: DefaultsKeys.aiPromptQaTutor
            case .chapterAnalysis: DefaultsKeys.aiPromptChapterAnalysis
            case .mcqQuiz: DefaultsKeys.aiPromptMcqQuiz
            case .guidedStudy: DefaultsKeys.aiPromptGuidedStudy
        }
    }

    var defaultPrompt: String {
        switch self {
            case .qaTutor:
                return """
                Trả lời câu hỏi của người đọc dựa trên nội dung thực tế trong sách, giải thích rõ ràng, \
                dẫn nguồn chương hoặc trang dưới dạng văn bản thuần, và gợi mở câu hỏi ôn tập khi phù hợp.
                """
            case .chapterAnalysis:
                return """
                Phân tích có cấu trúc cho chương hoặc phần hiện tại: luận điểm chính, thuật ngữ quan trọng, \
                mối liên hệ giữa các ý và 3–5 điểm cốt lõi cần ghi nhớ, kèm dẫn nguồn chương/trang.
                """
            case .mcqQuiz:
                return """
                Tạo 3–5 câu hỏi trắc nghiệm kiểm tra mức độ hiểu sâu nội dung đã đọc bằng công cụ \
                study_present_quiz, kèm giải thích ngắn gọn và dẫn nguồn chương/trang cho từng câu.
                """
            case .guidedStudy:
                return GuidedStudyPhase.composedPrompt { $0.defaultPrompt }
        }
    }
}

// swiftlint:enable switch_case_alignment
