# Product Overview — LearnBook (`learnbook`)

> Vision, scope, and platform boundaries for LearnBook (`com.tungxuan.learnbook`). Domain → [domain-model.md](./domain-model.md), reading → [library-and-reading.md](./library-and-reading.md), AI study agent → [ai-study-agent.md](./ai-study-agent.md), UI → [navigation-and-screens.md](../design/navigation-and-screens.md). Topology → [ARCHITECTURE.md](../../../ARCHITECTURE.md).

## Purpose

LearnBook is a local-first study reader for EPUB and PDF. Readers import books per device and read, search, or annotate offline. They can use their own AI provider to discuss books in Chat or practice recall in Learn.

## Persona

- **Active Reader / Self-Learner:** Reads technical books, non-fiction, papers, or dense literature in `.epub` and `.pdf` on iPhone, iPad, and Mac. Wants fast offline reading, spoiler-safe AI Q&A, simple active-recall exercises, and control over API keys and self-hosted endpoints.

## Scope

**Current:**
- Platforms: iPhone, iPad (`TARGETED_DEVICE_FAMILY = "1,2"`), and native Mac (`iOS/iPadOS 26.0+`, `macOS 26.0+`). Regular-width iPad and Mac share one split layout; narrow iPad windows and iPhone use compact sheets.
- UI languages: English (`en`, source language and fallback) and Vietnamese (`vi`), backed by `Localizable.xcstrings`. First launch follows the system preferred language (matching Vietnamese or English, falling back to English), and an in-app language picker in Settings switches native app-owned UI immediately without changing AI answer language or user/book content.
- Formats: local `.epub` and `.pdf` import per device via Files/Finder or system "Open With".
- Reading: offline EPUB rendering (script-disabled `WKWebView`), native PDF rendering (`PDFKit`), whole-book search, highlights, notes, and [EPUB Read Aloud](epub-read-aloud.md).
- AI study: separate Chat and Learn conversations with optional book attachments, per-attachment Spoiler Guard, source jumps, and BYOK or self-hosted OpenAI-compatible providers. Older quiz and lesson cards remain readable.

**Out (deferred or excluded):**
- No remote book catalog or ZIP novel format.
- No multi-user accounts, hosted backend, or cloud sync of books, sessions, or API keys.
- See the [LearnBook roadmap](../../../tasks/index.md) for outstanding work.
- Deferred beyond current roadmap: session fork UI, automatic background memory extractors, full knowledge-graph rendering, vector/embedding RAG, WebDAV/cloud sync, and PDF page color inversion.
- Permanently excluded: dynamic internet JS extension downloading, `esbuild-wasm`, and `Vendor/` shell/Python/local-LLM binaries. *(Static bundled `pi-codemode` / `quickjs.wasm` is approved for personal/sideload-first use strictly against Swift-enforced book tools.)*
- No shared Swift package or build dependency on another app.

## Links

- Domain: [domain-model.md](./domain-model.md)
- Reading spec: [library-and-reading.md](./library-and-reading.md)
- Agent spec: [ai-study-agent.md](./ai-study-agent.md)
- UI & Layout: [navigation-and-screens.md](../design/navigation-and-screens.md)
- Contracts: [local-data.md](../contracts/local-data.md) · [pi-mobile-engine.md](../contracts/pi-mobile-engine.md)
- Decisions: [decisions/index.md](../decisions/index.md)
