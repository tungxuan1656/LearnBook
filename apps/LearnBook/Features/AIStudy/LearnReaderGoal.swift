import SwiftUI

struct LearnReaderGoal {
    let bookKey: String
    let importId: String
    let text: String
    let passage: PassageSelection?
    let unitIndex: Int

    func matches(_ attachment: BookAttachment) -> Bool {
        attachment.bookKey == bookKey && attachment.importId == importId
    }
}

extension EnvironmentValues {
    @Entry var startLearningFromReader: (@MainActor (LibraryItem, LearnReaderGoal?) async -> Bool)?
}

struct LearnReaderUnitUnlock: ViewModifier {
    @Binding var isPresented: Bool
    let goal: LearnReaderGoal?
    let viewModel: AIStudyViewModel
    let discard: (() -> Void)?

    func body(content: Content) -> some View {
        content.alert(
            String(localized: "learn.reader.unreadTitle", defaultValue: "Unread Section",
                   bundle: L10n.bundle, locale: L10n.locale),
            isPresented: $isPresented,
            presenting: goal
        ) { goal in
            Button(String(
                localized: "ai.spoiler.unlockConfirm", defaultValue: "Enable Whole Book Mode",
                bundle: L10n.bundle, locale: L10n.locale
            )) {
                Task { await viewModel.unlockReaderUnit(goal) }
            }
            Button(String(
                localized: "common.cancel", defaultValue: "Cancel",
                bundle: L10n.bundle, locale: L10n.locale
            ), role: .cancel) { discard?() }
        } message: { _ in
            Text(String(
                localized: "learn.reader.unreadMessage",
                defaultValue: "Spoiler Guard is blocking your selection. Allow AI to read the whole book?",
                bundle: L10n.bundle, locale: L10n.locale
            ))
        }
    }
}
