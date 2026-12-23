# Domain Model — LearnBook (`learnbook`)

> Entities, relationships, invariants, and state machines for `learnbook`. Overview → [overview.md](./overview.md). Physical storage → [local-data.md](../contracts/local-data.md). Engine bridge → [pi-mobile-engine.md](../contracts/pi-mobile-engine.md).

## 1. Relationship Map

```text
LibraryBook (key: <format>:<slug>, revision: importId)
  ├── 1──* OutlineItem (TOC / PDF outline, nested up to depth 16)
  ├── 1──1 ReadingPosition (committed device-local anchor bound to importId)
  ├── 1──* BookAnnotation (single-color highlight + optional plain note bound to importId)
  ├── 1──* StudyLesson / StudyPracticeCard / StudyAttempt (offline guided study loop bound to importId)
  └── 1──* BookAttachment ──*──1 StudySession (0–5 attachments per session)
                                      ├── Learn turns and plans
                                      └── Legacy quiz and lesson cards

ProviderConfig (BYOK / self-hosted endpoint)  ──* StudySession (selectable model)
```

## 2. Entities

| Entity | Description | Key Fields | Owner |
|---|---|---|---|
| **LibraryBook** | Locally imported EPUB or PDF book | `id` (slug), `format` (`epub` \| `pdf`), `bookKey` (`<format>:<slug>`), `title`, `author`, `unitCount` (linear spine items or pages), `importId` (UUID), `importedAt`, `coverPath?` | Local repository (`FileManager`) |
| **OutlineItem** | Navigation entry in TOC or PDF outline | `id`, `title`, `unitIndex`, `anchor?`, `children[]` | Parsed book metadata / `PDFDocument` |
| **ReadingPosition** | Committed last reading spot for current import | `bookKey`, `importId`, `unitIndex`, `scrollFraction` (or PDF vertical offset), `updatedAt` | `UserDefaults` |
| **BookAnnotation** | Single-color highlight + optional plain note bound to one book revision | `id`, `unitIndex`, `utf16Start`, `utf16Length`, `witness`, `quote`, `note?`, `createdAt`, `updatedAt` | Per-book `annotations.json` (`AnnotationStore`) |
| **StudyLesson / StudyPracticeCard / StudyAttempt** | Offline guided study plan (2–4 steps), transfer recall card, and learner attempts bound to one book revision | `id`, `goal`, `steps[]`, `currentStepIndex`, `prompt`, `rationale`, `unitIndex?`, `learnerAnswer?`, `revealedBeforeAttempt`, `outcome`, `createdAt` | Per-book `study_loop.json` (`StudyLoopStore`) |
| **StudySession** | Durable AI conversation | `sessionId`, `kind` (`chat` \| `learn` \| `followUp`), `title`, `attachments[]`, `updatedAt` | `pi-durable` SQLite (`pi_sessions.sqlite`) |
| **BookAttachment** | Session-local reference to a book revision | `alias`, `bookKey`, `importId`, `title`, `spoilerGuardEnabled` | Study session metadata |
| **QuizCard** | Legacy interactive MCQ retained in its transcript | `id`, `question`, `options[]`, `correctIndex`, `explanation`, `citation?`, `selectedIndex?` | Session transcript / SwiftUI state |
| **ProviderConfig** | Built-in provider metadata or custom OpenAI-compatible server | `id`, `kind` (`builtin` \| `custom`), `baseUrl?`, `modelIds[]` *(API key stored separately in Keychain)* | `LearnBookSettingsStore` + `KeychainService` |

## 3. State Machines

### Import & Overwrite

```text
idle ──► staging & validating ──► [bookKey exists?]
                                    ├── no  ──► commit ──► done
                                    └── yes ──► overwriteConfirm ──► commit | cancel
```

- External user files are copied read-only into app storage and never modified or deleted.
- Overwriting replaces the book with a new `importId`, resets its `ReadingPosition`, and permanently removes prior-revision `annotations.json` and `study_loop.json`.
- Prior `StudySession` attachments bound to the previous `importId` become read-only until upgraded or detached.

### Spoiler Guard (per BookAttachment)

```text
protected (default: maxAllowedUnit = committed ReadingPosition.unitIndex) ◄──► unlocked (full book)
```

- Enforced in Swift across **every** book-derived model input: `book_outline`, `book_read`, `book_search`, and user passage selection (`"Hỏi AI"`, including saved highlights and their attached notes).
- Temporary search peek jumps that have not committed `ReadingPosition` MUST NOT advance `maxAllowedUnit`.
- Each turn captures `(alias, bookKey, importId, maxAllowedUnit, spoilerGuardEnabled)` for each attachment. Turning the guard back on does not retract previously sent context.

### Agent Turn & Recovery

```text
idle ──► streaming (text / tool calls) ──► settled | interrupted | failed | cancelled
```

- Only one active turn runs per session at a time.
- On Stop, engine restart, book overwrite, or book delete, stale in-flight work/events MUST be invalidated immediately.
- After app kill or WebKit process termination, committed history reloads read-only and any unfinished turn transitions to `interrupted` (explicit user Retry required — never silently fire a paid network request on relaunch).

## 4. Invariants

- Use format-qualified `bookKey` (`epub:<slug>`, `pdf:<slug>`) everywhere so same-name `.epub` and `.pdf` files never collide.
- Offline reading, library browsing, TOC, whole-book search, and reading past transcripts MUST work with zero network access.
- `pi-mobile` MUST NOT access files outside scoped read-only tools for the turn's available attachments and its single fixed SQLite database (`pi_sessions.sqlite`).
- Deleting a book removes its book folder and `ReadingPosition` after confirmation while preserving independent `StudySession` conversations (showing `"Sách không còn trên máy"` until the user detaches or deletes the conversation); explicit conversation deletion purges SQLite rows, `presented_quizzes.json` and `presented_lessons.json` entries, and read-only snapshots with retryable recovery on failure, without removing per-book `study_loop.json` records.

## Links

- Overview: [overview.md](./overview.md)
- Library & reading: [library-and-reading.md](./library-and-reading.md)
- AI study agent: [ai-study-agent.md](./ai-study-agent.md)
- Local data: [local-data.md](../contracts/local-data.md)
