# Navigation and Screens — LearnBook (`learnbook`)

> Adaptive iPhone, iPad, and macOS navigation, screen inventory, and localization rules. Overview → [overview.md](../product/overview.md). Reading → [library-and-reading.md](../product/library-and-reading.md). AI Agent → [ai-study-agent.md](../product/ai-study-agent.md).

## 1. Adaptive Layout Strategy

LearnBook uses two layout classes driven by horizontal size class (`compact` vs `regular`):

- **Regular iPad & macOS — One Shared Split Workspace:**
  - **Library:** Adaptive multi-column grid/list with toolbar import (`+`), format filter, and Settings.
  - **Reader + AI Panel:** Main EPUB or PDF canvas alongside a collapsible trailing `.inspector` panel for **Chat Agent** (hidden until toggled via the lower-right AI button or `⌘\`, using native SwiftUI inspector sizing). **TOC / Outline** opens as a dedicated pushed route in the navigation stack.
  - **Keyboard shortcuts (Mac & iPad hardware keyboard):** `⌘F` Search, `⌘\` Toggle AI Panel, `⌘[` Back to Library, `←`/`→` Prev/Next chapter or page when chat input is unfocused.
- **iPhone & Narrow iPad Windows (`compact`) — Single-Column + Sheets:**
  - **Library:** Single-column list with `+` import button, format filter, swipe for Info/Delete, and Settings button.
  - **Reader:** Full-screen EPUB/PDF canvas with a compact header and floating lower-right controls.
  - **AI Agent:** Presented as a compact `.sheet` via `.inspector` (`.medium` / `.large`, or only `.large` at accessibility text sizes) so the active EPUB `WKWebView` or `PDFView` stays mounted without losing scroll position. **TOC / Outline** opens as a pushed route in the navigation stack.

## 2. Navigation Map

```text
[Startup] ──► Root TabView (.sidebarAdaptable on iPad/Mac): [Thư viện] | [Hội thoại] | [Học cùng sách]
              (auto-resumes last active EPUB/PDF on Thư viện if onScreen = true)
Thư viện ──► Library (.searchable, format filter, + import, Settings) ──► Reader (bookKey)
Hội thoại ──► Chat List (0–5 books) ──► Chat Detail
Học cùng sách ──► Learn List (0–5 books) ──► Goal / Assessment / Plan Review / Teaching Timeline
              └─► Practice List ──► Exercise / Hint / Attempt / Conclusion
Teaching Timeline ──► Plan sheet / Question dock / Contextual follow-up
Library --import--> System File Picker (.epub / .pdf)
Reader --search / ⌘F--> Book Search (sheet)
Reader --notes--> Annotations Sheet (highlights & notes list, edit/delete, peek jump, Markdown export, Ask AI)
Reader --study--> Resume exact-book Learn session in a sheet, or create an attached session
Reader --long-press / secondary click on Learn (saved practice only)--> Saved Offline Lessons (`Lộ trình` | `Ôn luyện`)
Reader --study current unit / selection--> Learn sheet with editable goal
Study Loop Sheet --write answer--> Answer Composer (pushed route)
Reader --AI / ⌘\--> AI Study Panel (conversations attached to open book; split inspector on regular iPad/Mac; sheet on compact)
AI Study Panel --source chip--> Transient Source Preview Sheet (`StudySourcePreviewSheet`, exact revision/unit; never writes progress or activeSession)
Reader --TOC--> Contents / Outline (pushed navigation route)
Reader --appearance--> Reading Appearance Sheet (themes, typography, EPUB alignment)
AI Study Panel --sessions--> Session Picker (switch / new / delete)
Chat or Learn --sources--> Attached Books (add / remove / upgrade / set book scope)
AI Study Panel --settings--> AI Configuration (direct sheet)
Settings (General Hub) ──► AI Configuration ──► Provider Detail
Settings (General Hub) ──► About (LearnBook overview & version footer)
```

On iOS and iPadOS tab bar visibility follows the active tab's navigation path: visible at its root and hidden on pushed screens. Reader lessons open in a sheet without switching tabs or changing the Reader's navigation stack; closing the sheet returns to the same Reader.

## 3. Screen Inventory

| Screen / Panel | Purpose | Key Elements | Key States |
|---|---|---|---|
| **Library (`Thư viện`)** | Browse, search & manage local EPUB/PDF books | `+` import, Settings, `.searchable` (title/author), format filter (`"Tất cả"` / `"EPUB"` / `"PDF"`), rows with format badge, title, author, unit count | Empty, Populated, Filtered, Importing, Overwrite Confirm |
| **Conversations (`Hội thoại`)** | Manage independent 0–5 book Chat Agent conversations | `+` new conversation (standalone or attach a book), Settings, list with title, single/multi-book / missing-book / stale-revision badge, rename via row menu, confirmed swipe/context delete, full-screen detail | Empty, Populated, Multi-Book, Missing Book, Stale Revision |
| **Reader (EPUB / PDF)** | Distraction-free offline reading | Top bar: Back and title/progress, with [Highlights & Notes / Search] → `Aa` (Appearance) → [Previous / Next] → TOC on the right; each bracketed pair shares a pill. Lower-right pill: Learn above the AI toggle. PDF reserves space below the page for the pill. EPUB also has a centered scroll-to-bottom button. EPUB `WKWebView` (with `<mark>` highlights) or `PDFView` (in-memory `PDFAnnotation` highlights), `SelectionActionBar` (`Đánh dấu`, `Ghi chú`), Kindle return bar while peeking | Loading, Reading, Error |
| **Annotations (`Ghi chú & Đánh dấu`)** | Browse, edit, jump, export & Ask AI on saved highlights/notes | Sorted list by chapter/page + offset, tap to peek jump, plain-note editor sheet, delete, `"Hỏi AI"` (Spoiler-guarded), `"Xuất Markdown"` (`ShareLink` + copy) | Empty, Populated, Error |
| **Study Loop (`Học tập & Ôn luyện`)** | Review previously saved offline lessons and practice | 2-segment sheet (`Lộ trình` \| `Ôn luyện`), dedicated question panel, `Viết câu trả lời` opens the composer, `Chưa chắc · Xem giải thích` reveals without an attempt, post-reveal rationale + revision-verified source peek, `"Cần ôn lại"` + `"Thử giải thích lại"` repair retry, `"Đã nắm"`, `"Bỏ qua"`, explicit step advance, lesson delete | Empty, Active Step, Revealed, Needs Repair, Practice Due |
| **Answer Composer** | Write a response for a guided step or practice card | Question recap and multiline draft; nonblank submission returns to the question and reveals its explanation. Back discards the draft without revealing or recording an answer. If the question changes, submission keeps the draft open and shows an alert | Drafting, Ready to Submit, Question Changed |
| **Book Search** | Whole-book offline search | Pill query field, `ăá` diacritic toggle, live progress/count, 500-match cap notice, snippets | Prompt, Scanning, Results, No-match |
| **Chat Agent** | Discuss, explain and research with `pi-mobile` | Free-form composer, attached books with per-book Spoiler Guard, consent, Markdown transcript, verified source chips, Stop/Retry. Retains historic quiz and lesson cards | Idle, Streaming, Interrupted, Read-Only Revision, Error |
| **Learn (`Học cùng sách`)** | Adaptive one-question-at-a-time tutoring | Editable goal, diagnostic assessment and approval/revision of the plan with prerequisites, teaching timeline, one MCQ or free-recall dock, contextual follow-up as a compact sheet or wide companion | Goal, Plan Review, Teaching, Awaiting Answer, Interrupted, Read-Only Revision |
| **Practice (`Ôn tập`)** | Work through a separate adaptive exercise | Open from Learn or a teaching step; resume the same problem and saved draft, request a hint, submit, end, or explicitly start the next problem | Setup, Solving, Interrupted, Concluded |
| **Knowledge Library** | Manage short saved concepts locally | Edit before saving; browse source status and related records; confirm removal even if the source is unavailable. At Learn or Practice start, review candidate text, source, and destination; select items or continue without them | Empty, Saved, Source Unavailable, Intake Review |
| **Settings (`Cài đặt`)** | General settings hub & app info | Main section (no header): AI Configuration (active summary), Read Aloud (`Đọc thành tiếng`), Language picker (`English` / `Tiếng Việt`, live switch & persisted), Translation (*coming soon*). `Khác` section: Feedback (*coming soon*, reserved for GitHub link), About (`AboutView`). Footer: display name (`LearnBook`) & version/build | Hub, Navigating |
| **AI Configuration (`Cấu hình AI`)** | Select active provider/model/effort & manage providers | Top `Đang sử dụng` section (cascading Provider → Model → Thinking/Effort; pickers hidden when no providers exist). `Nhà cung cấp AI` list (`NavigationLink` rows with status dot, custom name, `Đang dùng` badge, host/model count, swipe-to-delete) + direct `+ Thêm nhà cung cấp` button | Empty, Configured |
| **Provider Detail (`AIProviderDetailView`)** | Configure one OpenAI-compatible provider | Native inset-grouped `Form`: `OpenAI \| Custom` segmented picker, editable Name, Base URL, Keychain API Key (with eye toggle), `Use exact request URL`, Final Request URL preview + Copy, `Tải mô hình từ /models` + manual add + collapsible models list, then Test Model + `Kiểm tra kết nối` (requires a saved model; Auto tests the first saved model), dedicated red `Xóa nhà cung cấp` section | Editing, Fetching, Testing, Error |

Chat scrolls to the latest message when the composer takes focus; tapping the transcript dismisses the keyboard. Chat shows the sent message while the reply streams and replaces it with the saved message when the transcript reloads. Consecutive tool actions (including `codemode`) are collapsed by default, with left-aligned activity when expanded; verified sources and legacy study cards stay visible. The expanded Learn question uses up to 80% of the available height. For multiple choice, only the options scroll; oversized prompts can be opened in full separately. Confidence stays above Submit, next to a button for editing optional reasoning. Both Learn and Chat rows offer rename and require explicit confirmation before deletion. Source previews open the exact cited chapter or page without changing reading progress. The dock gives way to a compact progress state once the answer is sent. Thinking level is in AI Configuration only.

The EPUB header speaker opens a dedicated [Read Aloud player](../product/epub-read-aloud.md). It shows a centered active clip, chapter progress bar, speed, previous/play-pause/stop/next, and loading status. Playback advances to the next readable EPUB chapter, and the reader resumes near the last clip played when the sheet closes. At limited widths, annotations and font settings share an overflow menu; the speaker and chapter navigation stay visible. The PDF reader and standalone study-source previews have no read-aloud controls. Settings has a separate Read Aloud form for the private VieNeu URL, optional API key, connection check, and voice selection.

## 4. Visual Tokens & Themes

- Supports 5 built-in reading themes:
  - `Sách` (`#F7F1E3` / `#38342E`, default), `Xanh dịu` (`#EEF3F0` / `#29332F`), `Xanh lam` (`#EEF4F8` / `#29343B`), `Đêm` (`#1C1C1E` / `#D2D2D2`), `AMOLED` (`#000000` / `#C8C8C8`).
- Reading theme styles EPUB canvas and reader chrome (darkening chrome only for PDF; PDF page content stays original). The AI Study Panel and Settings follow standard system light/dark appearance (matching the active theme scheme on compact iPhone sheets).

## 5. Localization Rules

- **Supported UI languages:** English (`en`, source language and fallback) and Vietnamese (`vi`), authored in Xcode String Catalog `apps/LearnBook/Resources/Localizable.xcstrings` (plus `InfoPlist.xcstrings` for Info.plist permission prompts). On first launch without a saved preference, LearnBook matches the system preferred language (`vi` or `en`, falling back to `en`).
- **In-app language selection:** Users switch between `English` and `Tiếng Việt` inside **Settings → Language** without using system Settings. The choice persists in `UserDefaults` (`appLanguage`) and updates native app-owned SwiftUI and Foundation-resolved strings immediately without translating book content, notes, conversations, or changing AI answer language.
- **Localization discipline:**
  - All user-facing SwiftUI and Foundation strings MUST use semantic localization keys backed by `Localizable.xcstrings` with English `defaultValue`s and route through the active in-app bundle/locale (`String(localized: "library.overwrite.title", defaultValue: "Overwrite Book?", bundle: L10n.bundle, locale: L10n.locale)`).
  - Preserve string interpolations, locale-aware number/date formatting (`.locale(L10n.locale)`), and English plural/substitution rules where counts appear.
  - Persist raw book-provided TOC/outline titles (`""` when unnamed) and resolve app-generated fallback labels (`Section N` / `Page N`) at display time so switching languages updates unnamed groups without altering author-provided titles. Books cached before this rule retain previously persisted fallback labels verbatim until re-imported rather than guessing whether a saved title came from the book.
  - Keep code identifiers, comments, logs, and docs in English.

## Links

- Overview: [overview.md](../product/overview.md)
- Reading: [library-and-reading.md](../product/library-and-reading.md)
- AI Agent: [ai-study-agent.md](../product/ai-study-agent.md)
- Platform ADR: [pdf-and-platform.md](../decisions/pdf-and-platform.md)
