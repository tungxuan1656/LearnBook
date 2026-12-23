# English UI and In-App Language Selection

- **Status:** `done`
- **Owner:** Agent (`english-localization` worktree)
- **Specs:** [Product Overview](../docs/learnbook/product/overview.md), [Navigation and Screens](../docs/learnbook/design/navigation-and-screens.md), [Local Data Contract](../docs/learnbook/contracts/local-data.md)

## Scope

- Add full English (`en`) UI localization to `apps/LearnBook/Resources/Localizable.xcstrings` with English (`en`) as source/fallback language while following the system preferred language (`vi` or `en`, falling back to `en`) on first launch and retaining full Vietnamese (`vi`) support.
- Add an in-app language picker (`Tiếng Việt` / `English`) inside LearnBook Settings, persist the selection in `UserDefaults`, and update all native app-owned SwiftUI and Foundation-resolved UI immediately without requiring system Settings.
- Preserve string interpolations, plural forms, and locale-aware formatting; localize any remaining hardcoded app-owned Vietnamese UI/fallback strings.
- Do not translate book content, notes, conversations, or previously stored user content, and do not change AI answer language or prompt templates.
- Update canonical docs to describe supported UI languages and the in-app language picker.

## Non-Goals

- Public README promotion, screenshots, or marketing assets.
- Changing bundle IDs, signing, Keychain/storage identities, or modifying `main`.
- Translating AI system prompts or user-authored data.

## Acceptance

- All app-owned strings in `Localizable.xcstrings` have accurate, natural English (`en`) translations alongside `vi`, with intact interpolations and English plural rules where counts appear.
- Settings exposes an in-app picker for `English` and `Tiếng Việt`, follows the system preferred language on first launch (matching `vi` or `en`, falling back to `en`), persists explicit choices across relaunch, and updates Library, EPUB/PDF Reader, Settings, AI Study UI, Conversations, Learn/Practice, Search, Annotations, Read Aloud, and Foundation-resolved errors/actions without mixing languages.
- Automated tests cover both switch directions, persistence across relaunch, interpolation/plural forms, and Foundation error/message localization.
- Engine build (`npm ci && npm run build`) and `./init.sh` (format, strict lint, engine tests, iPhone/iPad/macOS builds, iPhone unit tests) pass; simulator/manual runtime verification evidence is recorded.

## Inline Plan

1. Verify `engines/pi-mobile` build and empirically confirm how iOS/macOS 26 Foundation resolves `Localizable.xcstrings` with explicit `Locale`.
2. Add `AppLanguage` and `AppLocalization` (`@Observable` main-actor + lock-backed `nonisolated` access), persist `appLanguage` in `SettingsStore` (`DefaultsKeys.appLanguage`), wire `.environment(\.locale, ...)` in `AppRoot`, and add the language picker to `SettingsView`.
3. Route all `String(localized:)` calls, Foundation `.formatted(...)` calls, and remaining app-owned fallback strings through `AppLocalization.locale`, fixing any cached localized strings (`StudyAnswerView.title`, `LoadingView.message`, etc.).
4. Populate complete English translations (and English plural variations where needed) in `Localizable.xcstrings` for all entries, plus new keys for the language picker and newly localized app-owned strings.
5. Add focused tests for catalog parity, interpolation/pluralization, both switch directions, relaunch persistence, and Foundation error/UI resolution; verify live switching in the Simulator across Library, EPUB reader, Settings, AI Study UI, and localized actions/errors.
6. Update canonical docs (`overview.md`, `navigation-and-screens.md`, `local-data.md`) and run full `./init.sh` verification.

## Verification and Handoff

- **Engine build:** `(cd engines/pi-mobile && npm ci && npm run build)` succeeded (`dist/engine.js` + `dist/quickjs.wasm`).
- **Full `./init.sh` verification:** Passed (`exit 0`, zero warnings) after switching default language, `sourceLanguage`, `developmentRegion`, `CFBundleDevelopmentRegion`, and all 713 Swift `defaultValue:` strings to English:
  - `swiftformat --lint apps --verbose`: PASS
  - `swiftlint lint --strict apps`: PASS (0 violations across 170 files)
  - `verify_pi_mobile_bundle`: PASS (`tsc --noEmit` + 20/20 Node tests)
  - iPhone 17 Pro (`iOS 26.5`) build: PASS (`en.lproj` + `vi.lproj` verified in app bundle)
  - iPad (`iOS 26.2`) build: PASS
  - Unsigned macOS build: PASS (`en.lproj` + `vi.lproj` verified in `Contents/Resources/`)
  - `LearnBookTests` on iPhone 17 Pro (`iOS 26.5`): PASS, including 10 `AppLocalizationTests` and 2 `TOCLocalizationTests` covering system-language startup (`vi`, `en`, unsupported fallback), `en ↔ vi` persistence across relaunch, live switching across Library, EPUB/PDF Reader, Settings, AI Study UI, Study Loop, unnamed EPUB 3/EPUB 2 TOC and PDF outline fallback labels switching after import without altering book-provided or legacy cached titles, Foundation errors on main and background threads, English plural and substitution forms, `@Observable` tracking invalidation, AI prompt invariance, synthetic EPUB annotation export, and compiled `en`/`vi` bundle key parity.
- **Simulator runtime check:** Installed and launched `LearnBook.app` on the booted iOS Simulator (`com.tungxuan.learnbook`) with cleared `appLanguage` (verified Vietnamese launch: `Thư viện`, `Hội thoại`, `Học cùng sách`, `Chưa có sách`) and with persisted `appLanguage = en` across relaunch (verified English launch: `Library`, `Conversations`, `Learn`, `No Books Yet`, `Import Book`, `Refresh`, zero mixed languages).
- **Manual paths not exercised:** Interactive GUI tapping inside the Settings Language picker on physical iPhone/iPad/Mac, live EPUB reader/AI Study UI interactive switching on macOS/iPadOS desktop windows, and signed-device checks (Finder/Open With, Data Protection Keychain, live cloud/LAN providers, Read Aloud).
- **Handoff:** Worktree `/Users/tungdoan/orca/workspaces/LearnBook/english-localization` on branch `english-localization` (committed cleanly; `main` untouched at `3474e75`).
