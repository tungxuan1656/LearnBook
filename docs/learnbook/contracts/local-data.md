# Contract — Local Data (`learnbook`)

> Physical storage boundaries for `learnbook` under `Application Support/learnbook/`, app-private `UserDefaults`, and Apple Keychain. Domain → [domain-model.md](../product/domain-model.md). Engine → [pi-mobile-engine.md](./pi-mobile-engine.md).

## Stores

| Boundary | Physical Store | Root / Key | API / Owner |
|---|---|---|---|
| Local EPUB Repository | File system (`FileManager` + `Codable`) | `Application Support/learnbook/epubs/<slug>/` (`book.epub`, `metadata.json`, optional `cover.<ext>`, optional `annotations.json`, optional `study_loop.json`) | `FileEPUBRepository`, `AnnotationStore` & `StudyLoopStore` |
| Local PDF Repository | File system (`FileManager` + `Codable`) | `Application Support/learnbook/pdfs/<slug>/` (`book.pdf`, `metadata.json`, optional `cover.png`, optional `annotations.json`, optional `study_loop.json`) | `FilePDFRepository`, `AnnotationStore` & `StudyLoopStore` |
| `pi-durable` Session & Proposal Store | SQLite (system `libsqlite3`) + JSON | `Application Support/learnbook/sessions/pi_sessions.sqlite` (single fixed path; no caller-selected paths), `sessions/presented_quizzes.json`, and `sessions/presented_lessons.json` | `SQLiteService` & `StudyToolService` (exclusive owners on behalf of `pi-mobile`) |
| Reading Positions & Resume | `UserDefaults` | `LEARNBOOK_POSITIONS_V1` (keyed by `<format>:<slug>`, revision-bound to `importId`), `LEARNBOOK_ACTIVE_SESSION` | `ReadingPositionStore` |
| App Settings, Typography & Prompt Presets | `UserDefaults` via `@Observable` | `appLanguage`, `readingTheme`, `font`, `fontSize`, `lineHeight`, `epubTextAlignment`, `aiActiveModel`, `aiProvidersV2` / `aiCustomProviders` (non-secret metadata only), `aiThinkingLevel`, `aiPromptQaTutor`, `aiPromptChapterAnalysis`, `aiPromptMcqQuiz`, `aiGuidedPhaseMeasure`, `aiGuidedPhasePlan`, `aiGuidedPhaseTeach`, `aiGuidedPhasePractice`, `LEARNBOOK_AI_CONSENTED_DESTINATIONS_V2` | `SettingsStore` |
| Provider API Keys | Apple `Keychain` (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`) | Service `com.tungxuan.learnbook`, keyed by provider ID (device-local, foreground access) | `KeychainService` |

## Rules

- Store all `learnbook` data under `Application Support/learnbook/` and `com.tungxuan.learnbook` defaults/Keychain; never read or write outside `learnbook`'s storage root.
- Use format-qualified `bookKey` (`epub:<slug>`, `pdf:<slug>`) for positions and sessions so an `.epub` and `.pdf` sharing a title never collide.
- Keep `pi_sessions.sqlite` owned exclusively by `SQLiteService` with one fixed path; Swift UI reads transcripts and session lists via `PiEngine` commands rather than mutating `pi-durable` tables directly.
- Learn diagnostics, plan revisions, questions and submitted answers live in SQLite conversation metadata. Separate Practice metadata stores exercise state, delivered hints, attempts, feedback, conclusions, and explicitly saved drafts. Record the current submission identity in the same commit as answer admission, so a failed response remains retryable after reopening. Keep undelivered reader goals in the window only; do not persist excerpt drafts.
- Never write API keys into `UserDefaults`, `pi_sessions.sqlite`, transcripts, or logs.
- **Book deletion & overwrite vs. annotations, study loop, and conversations:** Confirmed book delete removes the book folder (`epubs/<slug>/` or `pdfs/<slug>/` — permanently deleting its revision-bound `annotations.json` and `study_loop.json`) and its `ReadingPosition`, after invalidating any active AI turn targeting that book. Overwriting replaces the book folder with a new `importId` and permanently removes prior-revision highlights, notes, and guided study records. Study conversations and session-owned presentations (`presented_quizzes.json`, `presented_lessons.json`) remain intact and show a missing-book badge (`"Sách không còn trên máy"`) until explicitly detached or deleted by the user.
- **Per-revision `annotations.json` and `study_loop.json` integrity:** `AnnotationStore` and `StudyLoopStore` perform live-revision verification, sidecar reload, ID-scoped mutation, and atomic write under the same per-root lock as repository commit/delete (`EPUBRootLockTable` / `PDFRootLockTable`). Only an absent sidecar means empty; unreadable, corrupt, unsupported-version, or mismatched-`importId` files fail closed without destructive overwrite, and stale readers never recreate a deleted book directory.
- **Explicit conversation deletion & presentation sidecar integrity:** Explicit conversation delete retains an ID-only retryable pending-purge marker until SQLite rows, `presented_quizzes.json` and `presented_lessons.json` entries for that `sessionId`, and read-only snapshots all succeed (on both explicit delete and startup pending-purge flush). Unreadable/corrupt presentation files refuse destructive writes on presentation and `deleteSession` without blocking ordinary chat or book deletion, and deleting a conversation never deletes saved per-book `study_loop.json` records.

- The origin conversation owns `learnbook.knowledge` records in `pi-durable` SQLite. Each record holds a stable ID, reviewed label and summary, origin `(sessionId, entryId)`, required scope, and optional `related` or `prerequisite` link. Generic session listings do not expose the records. Destination metadata retains admitted IDs and scope for replay checks.
- Removing a record clears incident links; purging a conversation removes its owned records. Ineligible records with retained origins remain locally readable and removable. See the [provenance contract](pi-mobile-engine.md#cross-session-provenance).

## Avoid

- Do not introduce `SwiftData` or `Core Data`.
- Do not store raw `.epub`/`.pdf` text duplicates in SQLite when files are already local (extract on demand via `EPUBTextProjection` / `PDFKit`).
- Do not add a filesystem Markdown skills store or mutate original `.epub`/`.pdf` archives when saving highlights.

## Links

- Repository boundaries: [standalone-repository.md](../decisions/standalone-repository.md)
- EPUB ADR: [epub-reader.md](../decisions/epub-reader.md)
- PDF ADR: [pdf-and-platform.md](../decisions/pdf-and-platform.md)
- Engine contract: [pi-mobile-engine.md](./pi-mobile-engine.md)
- Security: [SECURITY.md](../../../SECURITY.md)
