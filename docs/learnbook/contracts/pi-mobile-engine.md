# Contract — Embedded `pi-mobile` Engine (`learnbook`)

> Architecture and bridge contract between Swift `PiEngineKit` (`apps/LearnBook`) and the static JavaScript bundle (`engines/pi-mobile`). Adapted selectively from MIT-licensed `Reindeer-AI/pi-ios` (pinned baseline commit `5cc3b7f2a12d5e8daa14cc6e27f0f22e638526fe`), stripping shell/Python/llama.cpp and dynamic extensions. Decision → [pi-mobile-engine ADR](../decisions/pi-mobile-engine.md). Behavior → [ai-study-agent.md](../product/ai-study-agent.md).

> **Verification status:** Static `pi-mobile` bridge, recovery barrier, native tool services, and adaptive AI Study UI are live and verified by automated Node `pi-durable` tests, focused unit tests, and real hidden `WKWebView` E2E tests against a local loopback mock server (built on iPhone, iPad, and unsigned macOS). Live real-device cloud + LAN Ollama/vLLM, real OS WebContent kill, and signed macOS Data Protection Keychain smoke tests remain manual release gates.

## 1. Runtime Topology

```text
SwiftUI (iPhone / iPad / Mac)
  │ commands / streaming events
  ▼
PiEngineKit (Swift @MainActor)
  ├── Hidden 1×1 WKWebView (inactiveSchedulingPolicy = .none, scheme learnbook-pi://)
  ├── EngineSchemeHandler ──► serves static dist/{index.html,engine.js,quickjs.wasm} from app bundle (never exposed to EPUB WebView)
  ├── SQLiteService       ──► fixed path Application Support/learnbook/sessions/pi_sessions.sqlite (rollback on lost engine)
  ├── NetProxy            ──► streaming URLSession fetch + native cancellation, scoped to active provider endpoint
  ├── BookToolService     ──► read-only EPUB/PDF outline, read, search (enforces Spoiler Guard + importId bound)
  └── StudyToolService    ──► replay-idempotent MCQ quiz & guided lesson proposals (`presented_quizzes.json`, `presented_lessons.json`)
  ▲ WKScriptMessageHandler ("pi") + custom scheme RPC
  │
engines/pi-mobile/dist/{engine.js,quickjs.wasm} (static esbuild bundle + pinned quickjs-wasi Wasm, platform: browser, target: safari17)
  ├── @earendil-works/pi-ai       (pinned lockfile; multi-provider streaming/tool-calling + app-local CustomProvider via createProvider)
  ├── @earendil-works/pi-durable  (pinned lockfile; durable SQLite sessions, auto-compaction with backgroundTokens: 0, event stream, codemode)
  ├── @earendil-works/pi-codemode (portable InlineCodemodeSandbox + quickjs.wasm; models: false, no ExecutionEnv, bounded host caps)
  └── Turn-mode prompts and tools; native authority for book access
```

## 2. Explicit Build & Packaging Contract (`engines/pi-mobile/`)

- Source lives outside `apps/` at `engines/pi-mobile/` (TypeScript + `esbuild`, pinned `package-lock.json`).
- **Explicit build outside Xcode (gitignored `dist/`):**
  1. Run `cd engines/pi-mobile && npm ci && npm run build` explicitly before opening or archiving `apps/LearnBook.xcodeproj`.
  2. `engines/pi-mobile/dist/` (`engine.js`, `index.html`, `quickjs.wasm`) is gitignored.
  3. Xcode copies `dist/{index.html,engine.js,quickjs.wasm}` as read-only bundle resources and **fails the build with a clear error message** if any artifact is missing (Xcode never invokes `npm`/`node` implicitly).
  4. `init.sh` checks Node/bundle prerequisites and verifies the built bundle without installing dependencies.
- **Hard exclusions (personal/sideload-first minimalism):**
  - Static bundled `@earendil-works/pi-codemode/portable` + pinned `quickjs.wasm` is permitted under engine-only CSP `'wasm-unsafe-eval'` (`models: false`, no `ExecutionEnv`, bounded host memory/poll/wall-clock/nested-call caps; only read-only book tools callable from codemode).
  - MUST NOT bundle `esbuild-wasm`, dynamic internet extension loaders, `pi-coding-agent`, `pi-tui`, or `pi-mcp`.
  - MUST NOT bundle `Vendor/` binaries (a-Shell, dash, CPython, llama.cpp), Crabbox, GitHub tools, or browser automation.
  - Any unguarded Node built-in import, external import, or computed `require()`/`import(expr)` remaining in `dist/engine.js` fails `npm run build`.

## 3. Native Book & Study Tools (`defineTool` — Multi-Book Set of 5 + Sandboxed `codemode`)

All book tools execute in Swift via `PiEngine` bridge and pin all 1–5 attached book revisions atomically at turn start `(alias, bookKey, importId, maxAllowedUnit, spoilerGuardEnabled)`. `bookId` is optional ONLY when omitted and exactly 1 book is attached; an unknown `bookId` always returns `unknown_book_id`, and omitting `bookId` with >1 book returns `book_id_required` with `availableBooks`.

| Tool | Input | Output | Guardrails |
|---|---|---|---|
| `book_outline` | `{ bookId?: String }` | Ordered TOC / PDF outline list (`bookId`, `bookKey`, `items`) | Scoped to pinned `(alias, bookKey, importId)`; **Spoiler Guard:** omits entries with `unitIndex > maxAllowedUnit`; capped at 200 items |
| `book_read` | `{ bookId?: String, unitIndex: Int, offsetChars?: Int, maxChars?: Int }` | `{ bookId, bookKey, unitIndex, title, text, hasMore, nextOffset }` | **Spoiler Guard:** rejects `unitIndex > maxAllowedUnit` with structured `spoiler_blocked` error naming `maxAllowedUnit`; `maxChars` capped (default 6,000, max 12,000); emits verified `details.learnbookSources` on non-empty success |
| `book_search` | `{ bookId?: String, query: String, ignoreDiacritics?: Bool, maxResults?: Int }` | `{ bookId, bookKey, query, matches, noExtractableText }` | Reuses offline EPUB/PDF search; **Spoiler Guard:** filters out `unitIndex > maxAllowedUnit`; default 10, max 20 results per call; emits verified `details.learnbookSources` on non-empty matches |
| `study_present_quiz` | `{ quizId: String, questions: [ { id, question, options: [String], correctIndex: Int, explanation: String, citation?: String } ] }` | `{ presented: true, count, quizId }` | **MCQ only** (1–5 items per call). **Replay-idempotent** by `quizId` and owned strictly by `sessionId`. Excluded from `codemode` |
| `study_propose_lesson` | `{ proposalId: String, bookId?: String, goal: String, steps: [2..4], practicePrompt: { id, prompt, rationale, unitIndex? } }` | `{ presented: true, duplicate, proposalId, stepCount }` | **Single-book guided study plan** (`callers: ["model"]`, excluded from `codemode` and 0-book turns). Swift resolves `bookId` against armed book pins, validates unit range unconditionally (`unit_out_of_range`), enforces `spoiler_blocked` when Guard ON, checks replay idempotency on normalized payload + `(bookKey, importId)`, persists in `presented_lessons.json`, and never fabricates `learnbookSources` chips |

- **Shared per-turn caps & provenance:** Direct tool calls and nested `codemode` calls share a per-turn budget (24 tool calls, 64,000 chars of book evidence), and parent `codemode` text output is capped at 32,000 chars. `wrapCodemodeForProvenance` collects verified `details.learnbookSources` from child book-tool calls onto the parent `codemode` tool-result `details` without replacing upstream `calls`; vetted `"Hỏi AI"` user passages store `learnbookSources` on `learnbook.user` entry `data`. Neither prose nor forged script JSON can fabricate source chips.
- **Session rename (`session.rename`):** Writes the Chat or Learn title in the existing session metadata, without touching activity, attachments, or transcript. Normalizes to one line and rejects blank titles or titles over 120 UTF-16 units.
- **Attachment mutations (`session.updateAttachments`):** Supports `attach` (cap 5, no duplicate `bookKey`, monotonic aliases), `detach`, `upgradeRevision` (resets Spoiler Guard ON with a fresh alias), and `setSpoilerGuard`, fenced by `(expectedAliases, expectedNextAliasIndex)` and mutual-excluded against active turns/deletes.

Notes tools (`study_notes_read` and `study_notes_write`) and standalone short-answer grading cards are not supported.

### Learn and Practice session contract

- `session.create` fixes `kind` to `chat`, `learn`, `practice`, or an internal `followUp`. Records predating `kind` read as `chat`, even if their old `presetId` was a guided preset. The follow-up identifies a committed assistant entry by parent session and entry ID. It is excluded from both top-level lists and purged with its parent. It uses the excerpt, not inherited book access, so it cannot retain a stale Spoiler Guard scope.
- `session.send` checks the existing kind. For Learn, `learn_ask_question` commits one open MCQ or free-recall question and ends the generation turn, releasing the provider lock. New lessons require a diagnostic and approval of the current plan revision before teaching. The engine checks stable topic IDs and acyclic prerequisites. Legacy flat plans and MCQs remain resumable.
- A typed `learnAnswer` validates the current question ID, choice, free-recall answer or explicit unknown, confidence, and optional reasoning. Admit the model request and record the answer atomically in SQLite. Public snapshots omit the pending key and the original question tool arguments. If generation stops after admission, explicit Retry continues that turn without resubmitting the answer.
- `study_present_quiz` and `study_propose_lesson` remain legacy bridge and replay contracts. App-originated turns do not expose them to the model.
- Practice uses typed start, hint, submit, conclude, and next actions fenced by revision and exercise identity. Admission records the action with its request ID; Retry does not repeat the action. Project structured exercise state, not raw tool arguments or a pre-conclusion solution.

### Cross-session provenance

- **Scope:** Resolve the entire inherited scope to proven bookless history or one host-verified pin: `bookKey`, `importId`, `maxAllowedUnit`, and `spoilerGuardEnabled`. Book-backed reuse requires that exact single pin and no extra attachments in the destination. Bookless knowledge may be selected in a destination with books. A citation alone is not proof. Mixed, detached, replaced, missing, or unverified history cannot be reused; peeking does not advance the bound.
- **Recovery:** An ineligible handoff falls back to a new learner-entered topic. Local knowledge list and removal remain available when source reuse is blocked.
- Accept selected knowledge IDs only on the first Learn goal or Practice start, after review of the items and destination. Revalidate origin, selected records, pinned book scope, and the exact resolved provider request URL on later sends or Retry. Older consent-shaped destination keys do not prove the route and cannot authorize replay. Block admission if validation fails, including when history or compaction could replay the context. Start a fresh session without it rather than replaying unverified data.

## 4. Provider, Streaming `NetProxy` & Storage Details

- **Custom providers:** Register user-configured OpenAI-compatible servers via `pi-ai`'s `createProvider(...)` using the app-local `CustomProvider` type.
- **Streaming `NetProxy`:** Implement streaming HTTP/SSE fetch over the custom scheme with native `URLSession` task cancellation (buffered fetch is insufficient for streaming). Require the configured provider origin and configured path scope (exact path in exact URL mode); reject redirects. Require HTTPS for non-local AI endpoints in both provider probes and streaming, independently of ATS. Plain HTTP is allowed only for `localhost`, loopback literals, and RFC 1918 IPv4 literals. Observe iOS Local Network permission (`NSLocalNetworkUsageDescription` for LAN self-hosted endpoints).
- **Credentials:** Store API keys in Apple Keychain (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`). The adapter receives placeholder auth; native `NetProxy` applies real auth when a Keychain key is configured. Keyless providers send no app-injected auth.
- **Fixed-path `SQLiteService`:** Implement the portable `pi-durable` `SqliteDatabase` adapter with one explicit owner, a single fixed DB path (`Application Support/learnbook/sessions/pi_sessions.sqlite`, no caller-selected paths), queued serialization, and **automatic rollback of any open transaction if the hidden WebView terminates or is replaced**.

## 5. Lifecycle, Recovery & Release Verification Gates

- **Startup:** App opens Library immediately without blocking on `WKWebView` boot; `PiEngine` starts lazily for conversation operations, such as loading Chat or Learn sessions or starting a turn.
- **No silent paid retries on recovery:** On app relaunch or `onTermination` WebView rebuild, reopen committed session history from SQLite **read-only** (using a disposable snapshot if a live WAL exists), mark unfinished turns `interrupted`, and require explicit user Retry. Do NOT blindly invoke upstream `Harness.resume()` if it could reschedule an interrupted paid API call.
- **SQLite close boundary:** Read-only reopen, queries, and close leave the source DB/WAL/SHM unchanged. Disposable live-WAL snapshots are cleaned on close and swept on the next open/reset/close after a crash. Explicit session purge reports snapshot cleanup failures for retry. Closing a previously writable generation rolls back uncommitted work and may checkpoint committed WAL frames.
- **Stale event invalidation:** Stop, engine restart, book overwrite (`importId` change), or book deletion MUST invalidate any in-flight turn ID for the affected book and discard late events.
- **Release verification gates:**
  1. `npm run build` in `engines/pi-mobile` builds and validates the browser bundle, including its import rules.
  2. `./init.sh` checks existing bundle artifacts and forbidden imports, runs engine typecheck/tests (including crash-snapshot non-replay), builds the targets, and runs iPhone simulator tests including hidden `WKWebView` loopback E2E. The termination delegate is simulated.
  3. On signed iPhone and Mac, smoke-test a cloud provider with Keychain credentials and a keyless local OpenAI-compatible server. Verify signed macOS Data Protection Keychain and real OS WebContent kill/relaunch. On iPad, interact with Chat/Learn in two windows and verify Stop, recovery, and state isolation.

## Links

- Engine ADR: [pi-mobile-engine.md](../decisions/pi-mobile-engine.md)
- Agent behavior: [ai-study-agent.md](../product/ai-study-agent.md)
- Local data: [local-data.md](./local-data.md)
- Security: [SECURITY.md](../../../SECURITY.md)
