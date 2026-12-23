# ADR — Embedded Static `pi-mobile` Agent Engine (`learnbook`)

- **Date:** 2026-12-17
- **Status:** Accepted *(Static bridge, non-replay recovery barrier, and adaptive Study UI verified by automated Node, XCTest, and WKWebView E2E suites; signed real-device cloud + LAN Ollama/vLLM smoke gate remains a manual release check)*
- **Scope:** AI agent runtime, session durability, multi-provider LLM support, credential boundary, and App Store compliance for `learnbook`.

## Context

`learnbook` needs multi-turn conversational Q&A, tool-calling over local EPUB/PDF content, interactive MCQ quizzes, durable SQLite session history (reopen after app kill, context compaction for long books), and support for cloud API providers plus self-hosted OpenAI-compatible servers. Building and maintaining provider adapters, streaming tool-calls, and context compaction from scratch in Swift carries high ongoing cost, while desktop Node.js subprocesses are prohibited inside the iOS sandbox.

## Decision

Embed a slim, static JavaScript agent engine at `engines/pi-mobile/` following the core hidden-WebView pattern proven by MIT-licensed `Reindeer-AI/pi-ios` (pinned reference commit `5cc3b7f2a12d5e8daa14cc6e27f0f22e638526fe`), reusing only the minimal pieces needed for LearnBook:

- **Core JS & Wasm packages:** Track published upstream `earendil-works/pi` releases directly on exact lockfile pins: `@earendil-works/pi-ai`, `@earendil-works/pi-durable` (with `backgroundTokens: 0` so compaction never spends network budget outside an explicit user turn), `@earendil-works/chord`, and portable `@earendil-works/pi-codemode` (`InlineCodemodeSandbox` + pinned `quickjs.wasm`) via `esbuild` (`platform: "browser"`, `target: "safari17"`).
- **Explicit build outside Xcode:** Developers build gitignored `engines/pi-mobile/dist/` explicitly (`npm ci && npm run build`) before opening or archiving `learnbook`; Xcode only copies `dist/` and fails clearly if missing.
- **Native Swift host (`PiEngineKit`):** Run `dist/engine.js` in a hidden `1×1` `WKWebView` (`inactiveSchedulingPolicy = .none`, scheme `learnbook-pi://`) bridged to:
  - Fixed-path `SQLiteService` (`Application Support/learnbook/sessions/pi_sessions.sqlite`, automatic rollback on lost engine),
  - Provider-scoped streaming `NetProxy` (`URLSession` with native cancellation, separate ATS/LAN policy),
  - `BookToolService` (Spoiler-Guarded `book_outline`, `book_read`, `book_search` bound to `(bookKey, importId, committedBound)`),
  - `StudyToolService` (replay-idempotent MCQ `study_present_quiz`).
- **Safe recovery:** Reopen committed transcripts read-only on relaunch/WebView restart; mark interrupted turns explicitly and require user Retry (never silently reschedule paid API requests).
- **Credentials:** Keychain (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`) for API keys; `UserDefaults` for non-secret settings; see the [local-data contract](../contracts/local-data.md).
- **Personal/sideload-first runtime boundary:**
  - Static bundled `pi-codemode` (`quickjs.wasm` served from `learnbook-pi://app/quickjs.wasm` under engine-only `'wasm-unsafe-eval'`) is **approved** to let `pi` execute parallel, locally-filtered tool scripts (`Promise.all([tools.book_search, tools.book_read])`) strictly against our Swift-enforced book tools (`models: false`, no `ExecutionEnv`, bounded host wall-clock/poll/memory/nested-call caps).
  - Still strip all `Vendor/` native binaries (a-Shell, dash, CPython, llama.cpp), Crabbox, GitHub, browser automation, Watch, Widgets, `pi-coding-agent`, `pi-tui`, `pi-mcp`, `esbuild-wasm`, and all remote JS extension downloads.
- **Strict WebView isolation:** Keep `learnbook`'s EPUB WebView (`learnbook-epub://`, script-disabled) completely separate from `pi-mobile`'s hidden WebView (`learnbook-pi://`).

## Alternatives

| Option | Reason not chosen |
|---|---|
| Custom Swift-only agent loop | Forces re-implementing and maintaining streaming tool-calling across providers, durable SQLite replay, and context compaction |
| Remote self-hosted `pi` server | Breaks standalone mobile BYOK usage and requires uploading/syncing private books to an external server |
| Keep full `pi-ios` runtime (`Vendor/` + dynamic extensions) | Large binary/build footprint, unneeded shell/Python tools for reading, and App Store Guideline 2.5.2 risk |
| Use `pi-durable` IndexedDB storage instead of native `SQLiteService` | Untested WebKit origin/retention behavior on iOS; keep single native SQLite owner rather than designing two backends up front |

## Consequences

- Node/npm is required only for `engines/pi-mobile/`.
- Adds one hidden WebKit content process while AI features are active; process termination recovers committed transcripts from native SQLite without duplicating paid requests.
- See the [engine verification gates](../contracts/pi-mobile-engine.md#5-lifecycle-recovery--release-verification-gates) for bundle, simulator, and signed-device coverage.

## Links

- Engine contract: [pi-mobile-engine.md](../contracts/pi-mobile-engine.md)
- Study agent spec: [ai-study-agent.md](../product/ai-study-agent.md)
- Local data: [local-data.md](../contracts/local-data.md)
- Security: [SECURITY.md](../../../SECURITY.md)
