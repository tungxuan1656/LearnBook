# AGENTS.md

LearnBook is a local EPUB and native PDF study reader for iPhone, iPad, and Mac (26.0+). Use the `LearnBook` scheme and `com.tungxuan.learnbook` bundle ID. Keep the app, signing, and storage identities when changing repository tooling.

## Read When Needed

- [Architecture](ARCHITECTURE.md), [security](SECURITY.md), and [task roadmap](tasks/index.md).
- Product: [overview](docs/learnbook/product/overview.md), [domain model](docs/learnbook/product/domain-model.md), [library and reading](docs/learnbook/product/library-and-reading.md), [AI study agent](docs/learnbook/product/ai-study-agent.md), [LearnHarness](docs/learnbook/product/learnharness.md), and [EPUB Read Aloud](docs/learnbook/product/epub-read-aloud.md).
- Design: [navigation and screens](docs/learnbook/design/navigation-and-screens.md).
- Contracts: [local data](docs/learnbook/contracts/local-data.md) and [pi-mobile](docs/learnbook/contracts/pi-mobile-engine.md).
- [Decision index](docs/learnbook/decisions/index.md) and [distribution guide](fastlane/README.md).

Read the relevant spec or decision before changing behavior or architecture. Read only the selected task and relevant linked sources. Ask when evidence conflicts.

## Boundaries

- App source: `apps/LearnBook/`. Project: `apps/LearnBook.xcodeproj`. Tests: `apps/LearnBookTests/`. No shared Swift package or dependency on another repository's checkout.
- Use `ZIPFoundation` and `SwiftSoup` for EPUB, native `PDFKit` for PDF, Keychain for provider keys, and `UserDefaults` for non-secret settings. Preserve `Application Support/learnbook/`.
- Build the static JS/Wasm bundle separately in `engines/pi-mobile/`. Xcode copies gitignored `dist/` artifacts. Do not introduce dynamic JS extensions, `esbuild-wasm`, external executable runtimes, SwiftData, or Core Data.
- Write docs, code, and comments in English. Use `Localizable.xcstrings` for user-facing Vietnamese and English strings (routed via `L10n.bundle` and `L10n.locale`). Follow `SECURITY.md` for secrets and logging.

## Work Scope and Handoff

- Start only approved work. Do not revert unrelated changes. Use `harness-task` for non-trivial intake; keep bounded plans inline and avoid task records for small or read-only work.
- Use `tasks/task-<slug>.md` for durable work. Keep scope, acceptance, owner, status (`todo`, `active`, `blocked`, `done`), dependencies, evidence, blockers, and next action in that task. Update `tasks/index.md` only when roadmap scope or navigation changes.
- Agree ownership or integration order before parallel edits. Record baseline failures and repair only approved issues. Keep current behavior in canonical docs and tests, not task history.
- Mark done only after acceptance and full verification. Disclose uncommitted work and identify the accessible branch, commit, or PR when handing off.

## Verification

- `bash scripts/setup.sh` installs SwiftLint and SwiftFormat and configures the staged-Swift hook.
- Build the engine first: `(cd engines/pi-mobile && npm ci && npm run build)` (Node 22.19.0+). `./init.sh` validates the bundle, runs Node typecheck and tests, checks Swift format and strict lint, builds iPhone/iPad and unsigned macOS, and runs focused iPhone tests. Run it before completing a task, committing, or pushing.
- `./init.sh --quick` runs format and lint only. Verification stops on failure and never installs dependencies or fixes source. The pre-commit hook is not a substitute for full verification.
- Simulator and unsigned Mac checks do not prove minimum-OS runtime behavior, signed Finder / Open With sandboxing, signed macOS Data Protection Keychain, live-network EPUB isolation, live cloud / LAN provider behavior, or signed-device Read Aloud.
