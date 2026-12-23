import SwiftUI

struct ConversationsListView: View {
    @Binding var navigationPath: [Int]
    let epubRepository: any EPUBBookRepository
    let pdfRepository: any PDFBookRepository
    let progressStore: EPUBProgressStore
    let settingsStore: SettingsStore
    let kind: StudySessionKind
    let onPractice: () -> Void
    let onClose: () -> Void

    @State private var viewModel: ConversationsListViewModel
    @State private var renameTarget: StudySessionSummary?
    @State private var renameDraft = ""

    init(
        navigationPath: Binding<[Int]>,
        kind: StudySessionKind = .chat,
        epubRepository: any EPUBBookRepository,
        pdfRepository: any PDFBookRepository,
        progressStore: EPUBProgressStore,
        settingsStore: SettingsStore,
        onPractice: @escaping () -> Void = {},
        onClose: @escaping () -> Void = {}
    ) {
        _navigationPath = navigationPath
        self.kind = kind
        self.epubRepository = epubRepository
        self.pdfRepository = pdfRepository
        self.progressStore = progressStore
        self.settingsStore = settingsStore
        self.onPractice = onPractice
        self.onClose = onClose
        _viewModel = State(wrappedValue: ConversationsListViewModel(
            sessionKind: kind,
            settingsStore: settingsStore,
            epubRepository: epubRepository,
            pdfRepository: pdfRepository,
            progressStore: progressStore
        ))
    }

    var body: some View {
        contentArea
            .background(DesignTokens.backgroundWhite)
            .navigationTitle(listTitle)
        #if os(iOS)
            .toolbarTitleDisplayMode(.large)
        #endif
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    Button {
                        viewModel.showSettingsSheet = true
                    } label: {
                        Label(
                            String(localized: "settings.title", defaultValue: "AI Settings",
                                   bundle: L10n.bundle, locale: L10n.locale),
                            systemImage: "gearshape"
                        )
                        .labelStyle(.iconOnly)
                    }
                    .accessibilityIdentifier("conversationsSettingsButton")
                }

                if kind == .learn {
                    ToolbarItem(placement: .automatic) {
                        Button(String(localized: "practice.title", defaultValue: "Practice",
                                      bundle: L10n.bundle, locale: L10n.locale), action: onPractice)
                    }
                } else if kind == .practice {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(String(localized: "common.close", defaultValue: "Close",
                                      bundle: L10n.bundle, locale: L10n.locale), action: onClose)
                    }
                }
                PrimaryToolbarItem {
                    if kind == .practice {
                        newStandaloneButton
                            .labelStyle(.iconOnly)
                            .disabled(viewModel.isCreating)
                    } else {
                        newConversationMenu
                    }
                }
            }
            .sheet(isPresented: $viewModel.showSettingsSheet) {
                SettingsView(settingsStore: settingsStore)
            }
            .sheet(isPresented: $viewModel.showAttachPickerForNewChat) {
                BookAttachmentPickerSheet(
                    epubRepository: epubRepository,
                    pdfRepository: pdfRepository
                ) { item in
                    Task {
                        if let created = await viewModel.createConversation(attachedTo: item) {
                            navigationPath.append(created.id)
                        }
                    }
                }
            }
            .alert(
                kind == .learn
                    ? String(localized: "ai.session.deleteTitle", defaultValue: "Delete This Study Session?",
                             bundle: L10n.bundle, locale: L10n.locale)
                    : String(localized: "conversations.deleteTitle", defaultValue: "Delete this conversation?",
                             bundle: L10n.bundle, locale: L10n.locale),
                isPresented: Binding(
                    get: { viewModel.pendingDeleteSession != nil },
                    set: {
                        if !$0 {
                            viewModel.pendingDeleteSession = nil
                        }
                    }
                ),
                presenting: viewModel.pendingDeleteSession
            ) { session in
                Button(String(
                    localized: "common.delete", defaultValue: "Delete",
                    bundle: L10n.bundle, locale: L10n.locale
                ), role: .destructive) {
                    Task { await viewModel.deleteSession(session) }
                }
                Button(String(
                    localized: "common.cancel", defaultValue: "Cancel",
                    bundle: L10n.bundle, locale: L10n.locale
                ), role: .cancel) {
                    viewModel.pendingDeleteSession = nil
                }
            } message: { _ in
                Text(
                    String(
                        localized: "ai.session.deleteMessage",
                        defaultValue: "All messages and quizzes in this session will be permanently deleted.",
                        bundle: L10n.bundle, locale: L10n.locale
                    )
                )
            }
            .alert(
                renameTitle,
                isPresented: Binding(
                    get: { renameTarget != nil },
                    set: {
                        if !$0 {
                            renameTarget = nil
                        }
                    }
                ),
                presenting: renameTarget
            ) { session in
                TextField(renameTitle, text: $renameDraft)
                Button(String(
                    localized: "common.save", defaultValue: "Save",
                    bundle: L10n.bundle, locale: L10n.locale
                )) {
                    let title = renameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                    Task { await viewModel.renameSession(session, title: title) }
                }
                .disabled(renameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || renameDraft.utf16
                    .count > 120)
                Button(String(
                    localized: "common.cancel", defaultValue: "Cancel",
                    bundle: L10n.bundle, locale: L10n.locale
                ), role: .cancel) {}
            }
            .task {
                await viewModel.load()
            }
    }
}

private extension ConversationsListView {
    var newStandaloneButton: some View {
        Button {
            Task {
                if let created = await viewModel.createStandaloneConversation() {
                    navigationPath.append(created.id)
                }
            }
        } label: {
            Label(standaloneTitle, systemImage: kind == .practice ? "plus" : "bubble.left")
        }
    }

    var newConversationMenu: some View {
        Menu {
            newStandaloneButton
            Button {
                viewModel.showAttachPickerForNewChat = true
            } label: {
                Label(withBookTitle, systemImage: "book")
            }
        } label: {
            Label(
                kind == .learn ? standaloneTitle : String(
                    localized: "conversations.newAction", defaultValue: "New Conversation",
                    bundle: L10n.bundle, locale: L10n.locale
                ),
                systemImage: "plus"
            )
            .labelStyle(.iconOnly)
        }
        .disabled(viewModel.isCreating)
        .accessibilityIdentifier("newConversationButton")
    }

    var renameTitle: String {
        String(localized: "ai.session.rename", defaultValue: "Rename Session", bundle: L10n.bundle, locale: L10n.locale)
    }

    var listTitle: String {
        if kind == .practice {
            return String(
                localized: "practice.title",
                defaultValue: "Practice",
                bundle: L10n.bundle,
                locale: L10n.locale
            )
        }
        return kind == .learn
            ? String(localized: "learn.title", defaultValue: "Learn", bundle: L10n.bundle, locale: L10n.locale)
            : String(localized: "conversations.title", defaultValue: "Conversations",
                     bundle: L10n.bundle, locale: L10n.locale)
    }

    var standaloneTitle: String {
        if kind == .practice {
            return String(localized: "practice.new", defaultValue: "New Practice",
                          bundle: L10n.bundle, locale: L10n.locale)
        }
        return kind == .learn
            ? String(localized: "learn.newTopic", defaultValue: "Learn a Topic",
                     bundle: L10n.bundle, locale: L10n.locale)
            : String(localized: "conversations.newStandalone", defaultValue: "Standalone Conversation",
                     bundle: L10n.bundle, locale: L10n.locale)
    }

    var withBookTitle: String {
        kind == .learn
            ? String(localized: "learn.newWithBook", defaultValue: "Learn from a Book...",
                     bundle: L10n.bundle, locale: L10n.locale)
            : String(localized: "conversations.newWithBook", defaultValue: "Conversation with Book...",
                     bundle: L10n.bundle, locale: L10n.locale)
    }

    @ViewBuilder
    var contentArea: some View {
        if viewModel.isLoading && viewModel.rows.isEmpty {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if viewModel.rows.isEmpty {
            ContentUnavailableView {
                Label(
                    kind == .learn
                        ? String(localized: "learn.empty.title", defaultValue: "No lessons yet",
                                 bundle: L10n.bundle, locale: L10n.locale)
                        : String(localized: "conversations.empty.title", defaultValue: "No conversations yet",
                                 bundle: L10n.bundle, locale: L10n.locale),
                    systemImage: "bubble.left.and.bubble.right"
                )
            } description: {
                if let error = viewModel.errorMessage {
                    Text(error).foregroundStyle(.red)
                } else {
                    Text(
                        kind == .learn
                            ? String(
                                localized: "learn.empty.description",
                                defaultValue: """
                                Set a goal. AI will ask one question at a time and adapt to your answers.
                                """,
                                bundle: L10n.bundle, locale: L10n.locale
                            )
                            : String(
                                localized: "chat.empty.description",
                                defaultValue: "Discuss, research, or ask questions about your books with AI.",
                                bundle: L10n.bundle, locale: L10n.locale
                            )
                    )
                }
            } actions: {
                Button(standaloneTitle) {
                    Task {
                        if let created = await viewModel.createStandaloneConversation() {
                            navigationPath.append(created.id)
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(DesignTokens.accent)

                Button(withBookTitle) {
                    viewModel.showAttachPickerForNewChat = true
                }
                .buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier("conversations.empty")
        } else {
            List {
                if let error = viewModel.errorMessage {
                    Section {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
                Section {
                    ForEach(viewModel.rows) { row in
                        conversationRow(row)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(DesignTokens.backgroundWhite)
            .refreshable {
                await viewModel.load()
            }
        }
    }

    func conversationRow(_ row: ConversationsListViewModel.Row) -> some View {
        BookRowButton(accessory: .open) {
            navigationPath.append(row.id)
        } label: {
            VStack(alignment: .leading, spacing: DesignTokens.spacing4) {
                HStack(spacing: DesignTokens.spacing8) {
                    Text(row.session.title)
                        .font(DesignTokens.Typography.subheadline.weight(.semibold))
                        .foregroundStyle(DesignTokens.text)
                        .lineLimit(2)
                    if row.session.interruptedTurn != nil, row.session.learning?.pendingQuestion == nil {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
                attachmentSubtitle(for: row)
            }
        }
        #if os(iOS)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button {
                viewModel.pendingDeleteSession = row.session
            } label: {
                Label(String(localized: "common.delete", defaultValue: "Delete",
                             bundle: L10n.bundle, locale: L10n.locale), systemImage: "trash")
            }
            .tint(DesignTokens.error)
        }
        #endif
        .contextMenu {
            Button(renameTitle, systemImage: "pencil") {
                renameDraft = row.session.title
                renameTarget = row.session
            }
            Button(String(
                localized: "common.delete", defaultValue: "Delete",
                bundle: L10n.bundle, locale: L10n.locale
            ), systemImage: "trash", role: .destructive) {
                viewModel.pendingDeleteSession = row.session
            }
        }
        .accessibilityIdentifier("conversations.row.\(row.id)")
    }

    @ViewBuilder
    func attachmentSubtitle(for row: ConversationsListViewModel.Row) -> some View {
        if row.attachmentStatuses.count > 1 {
            let hasIssue = row.attachmentStatuses.contains(where: \.isReadOnly)
            let titles = row.attachmentStatuses
                .map(\.displayTitle)
                .filter { !$0.isEmpty }
                .joined(separator: ", ")
            HStack(spacing: 6) {
                badgePill(
                    String(
                        localized: "conversations.badge.multiBooks",
                        defaultValue: "\(row.attachmentStatuses.count) books",
                        bundle: L10n.bundle, locale: L10n.locale
                    ),
                    color: hasIssue ? .orange : DesignTokens.accent
                )
                if !titles.isEmpty {
                    Text(titles)
                        .font(DesignTokens.Typography.footnote)
                        .foregroundStyle(DesignTokens.muted)
                        .lineLimit(1)
                }
            }
        } else {
            attachmentSubtitle(row.attachmentStatus)
        }
    }

    @ViewBuilder
    func attachmentSubtitle(_ status: StudyAttachmentStatus) -> some View {
        // swiftlint:disable switch_case_alignment
        switch status {
            case .none:
                Text(String(localized: "conversations.badge.standalone", defaultValue: "Standalone chat",
                            bundle: L10n.bundle, locale: L10n.locale))
                    .font(DesignTokens.Typography.footnote)
                    .foregroundStyle(DesignTokens.muted)
            case let .live(att, currentTitle):
                HStack(spacing: 6) {
                    badgePill(att.format == .pdf ? "PDF" : "EPUB", color: DesignTokens.accent)
                    Text(currentTitle.isEmpty ? att.title : currentTitle)
                        .font(DesignTokens.Typography.footnote)
                        .foregroundStyle(DesignTokens.muted)
                        .lineLimit(1)
                }
            case let .staleRevision(att, _, liveTitle):
                HStack(spacing: 6) {
                    badgePill(
                        String(localized: "conversations.badge.staleRevision", defaultValue: "Older revision",
                               bundle: L10n.bundle, locale: L10n.locale),
                        color: .orange
                    )
                    Text(liveTitle.isEmpty ? att.title : liveTitle)
                        .font(DesignTokens.Typography.footnote)
                        .foregroundStyle(DesignTokens.muted)
                        .lineLimit(1)
                }
            case let .missingBook(att):
                HStack(spacing: 6) {
                    badgePill(
                        String(localized: "conversations.badge.missingBook", defaultValue: "Book no longer on device",
                               bundle: L10n.bundle, locale: L10n.locale),
                        color: .secondary
                    )
                    if !att.title.isEmpty {
                        Text(att.title)
                            .font(DesignTokens.Typography.footnote)
                            .foregroundStyle(DesignTokens.muted)
                            .lineLimit(1)
                    }
                }
            case let .repositoryError(att):
                HStack(spacing: 6) {
                    badgePill(
                        String(localized: "conversations.badge.readError", defaultValue: "Book read error",
                               bundle: L10n.bundle, locale: L10n.locale),
                        color: .red
                    )
                    if !att.title.isEmpty {
                        Text(att.title)
                            .font(DesignTokens.Typography.footnote)
                            .foregroundStyle(DesignTokens.muted)
                            .lineLimit(1)
                    }
                }
        }
        // swiftlint:enable switch_case_alignment
    }

    func badgePill(_ title: String, color: Color) -> some View {
        Text(title)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.12), in: Capsule())
    }
}
