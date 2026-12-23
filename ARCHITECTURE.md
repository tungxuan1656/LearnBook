# LearnBook Architecture

> Product scope: [LearnBook overview](docs/learnbook/product/overview.md). Trust boundaries: [SECURITY.md](SECURITY.md).

## Repository Layout

| Location | Responsibility |
|---|---|
| `apps/LearnBook/`, `apps/LearnBook.xcodeproj`, `apps/LearnBookTests/` | Native LearnBook application, shared scheme, and focused tests |
| `engines/pi-mobile/` | Source and lockfile for the static study engine; `dist/` is generated |
| `docs/learnbook/`, `docs/services/` | Product, design, contracts, decisions, and service integration |
| `tasks/` | Roadmap and task-local work records |
| `init.sh`, `scripts/`, `fastlane/` | Verification, setup, and iOS distribution |

The app builds from this checkout without a shared Swift package. See the [repository and app identity decision](docs/learnbook/decisions/standalone-repository.md).

## Application and Engine

- **Scope:** iPhone + iPad (`TARGETED_DEVICE_FAMILY = "1,2"`) + native Mac (`iOS/iPadOS 26.0+` / `macOS 26.0+`), display name `"LearnBook"`, bundle ID `com.tungxuan.learnbook`. The app UI supports English and Vietnamese via `Localizable.xcstrings`, with English as the source and fallback language. Includes local EPUB and native `PDFKit` readers, unified whole-book offline search, 5 reading themes, embedded `pi-mobile` Chat and Learn, offline annotations, and EPUB Read Aloud. See [docs/learnbook/product/overview.md](docs/learnbook/product/overview.md).
- **Stack:** SwiftUI, Foundation, Observation, `WebKit` (script-disabled `learnbook-epub://` WebView + separate hidden `1×1` `learnbook-pi://` WebView), MIT SwiftPM packages `ZIPFoundation` and `SwiftSoup` for EPUB, native `PDFKit` for PDF, Apple Keychain, and system `libsqlite3`.
- **Embedded Engine (`engines/pi-mobile/`):** Static `esbuild` bundle (`platform: "browser"`) of `@earendil-works/pi-ai` and `@earendil-works/pi-durable`, built explicitly before opening/archiving Xcode (gitignored `dist/`; Xcode copies only and fails clearly if missing). Native Swift `PiEngine` + `PiEngineCoordinator` bridge fixed-path `SQLiteService` (rollback on lost engine, disposable read-only snapshot reopen), provider-scoped streaming `NetProxy`, `BookToolService` (Spoiler-Guarded outline/read/search + passage validation), and `StudyToolService` (legacy quiz and lesson presentation data). Zero `Vendor/` binaries and zero `esbuild-wasm`/dynamic JS extensions. See [docs/learnbook/contracts/pi-mobile-engine.md](docs/learnbook/contracts/pi-mobile-engine.md).
- **Stores:** `Application Support/learnbook/` owns book revisions, their sidecars, and independent session data. `UserDefaults` stores positions and non-secret settings; Keychain stores API keys. See [docs/learnbook/contracts/local-data.md](docs/learnbook/contracts/local-data.md).

### Code Map (`apps/LearnBook/`)

| Location | Responsibility |
|---|---|
| `apps/LearnBook/LearnBookApp.swift`, `apps/LearnBook/App/` | Entry point (with unit-test host guard), `AppRoot` dependency composition, `Router` navigation and external `.epub`/`.pdf` open handoff |
| `apps/LearnBook/Features/Library/` | Local library view/model (parallel EPUB/PDF loading, format filter, `.fileImporter` & "Open With" overwrite flow, book deletion that preserves conversations), `EPUBInfoSheet`, `PDFInfoSheet` |
| `apps/LearnBook/Features/EPUBReading/` | Offline script-disabled `WKWebView` EPUB reader, `learnbook-epub://` `WKURLSchemeHandler`, theme CSS/HTML preparer, navigation policy, passage selection bridge, hierarchical TOC |
| `apps/LearnBook/Features/PDFReading/` | Native `PDFKit` reader (`PDFKitView`, `PDFReaderView`, `PDFReaderViewModel`, `PDFOutlineView`, `PDFPageAnchorMath`, single-page user selection for `"Hỏi AI"`) |
| `apps/LearnBook/Features/Reading/` | Shared reading appearance bottom sheet, vertical chapter pager, reader helpers |
| `apps/LearnBook/Features/Search/` | Unified offline whole-book search session (EPUB & PDF), search sheet UI, Kindle-style return bar |
| `apps/LearnBook/Features/AIStudy/` | Chat and Learn composer, turn coordination, transcript, source previews, and legacy quiz/lesson cards |
| `apps/LearnBook/Features/Conversations/` | Chat and Learn session lists, detail routes, and book attachment picker |
| `apps/LearnBook/Features/Annotations/`, `apps/LearnBook/Features/StudyLoop/` | Local highlights, notes, and access to previously saved offline lessons |
| `apps/LearnBook/Features/Settings/` | Provider, model, Read Aloud, and app settings |
| `apps/LearnBook/Domain/` | EPUB, PDF, AI study/provider/preset/quiz, search, reading theme, typography, and slug validation models |
| `apps/LearnBook/Persistence/` | `EPUB/`, `PDF/` (`FilePDFRepository`, `PinnedPDFHandle`), unified `ReadingPositionStore`, `KeychainService`, `Paths`, `DefaultsKeys`, `SettingsStore` |
| `apps/LearnBook/Services/` | `BookSearchService`, `ReadAloudPlayback`, `VieNeuClient`, and `PiEngine/` (`PiEngineCoordinator`, `PiEngine`, `EngineSchemeHandler`, `SQLiteService`, `NetProxy`, `BookToolService`, `StudyToolService`) |
| `apps/LearnBook/SharedUI/`, `apps/LearnBook/Shared/`, `apps/LearnBook/Resources/` | Reusable sheets/toasts, accessibility helpers, 5 reading themes (`DesignTokens`), bundled fonts, `Localizable.xcstrings` |
| `apps/LearnBookTests/` | Focused unit suites for persistence, reading, AI study and audio, plus `PiEngine*` WebView E2E |


## Boundaries

- **Code layers:** Domain models do not import SwiftUI, UIKit, AppKit, WebKit, or PDFKit. Persistence and services do not depend on feature views. Actors return results to UI coordination on `@MainActor`.
- **Trust boundaries:** EPUB `WKWebView` (`learnbook-epub://`, script-disabled) MUST remain strictly isolated from `pi-mobile` `WKWebView` (`learnbook-pi://`). Spoiler Guard MUST be enforced in Swift across every book-derived model input (outline, read, search, and passage selection), never by prompt text alone. `NetProxy` MUST stay scoped to the active configured provider destination (including redirects), never acting as a general-purpose proxy.

## Verification

- Use `./init.sh` for format, strict lint, `pi-mobile` bundle validation and tests, iPhone/iPad and unsigned macOS builds, and focused iPhone simulator tests. Use `./init.sh --quick` for format and lint only.
- See [AGENTS.md](./AGENTS.md) for coverage limits and [README.md](./README.md) for setup.
