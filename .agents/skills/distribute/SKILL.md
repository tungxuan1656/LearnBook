---
name: distribute
description: Build, sign, and upload a LearnBook iOS Release IPA to Diawi. Use when the user asks to distribute a build, build and upload an IPA, or invokes `distribute`.
---

# Distribute LearnBook (Diawi)

- Use `apps/LearnBook.xcodeproj`, scheme and target `LearnBook`, bundle ID `com.tungxuan.learnbook`.
- Never read, print, or `source` `.env`, credentials, or tokens. Fastlane can load a local `.env` for `DIAWI_TOKEN`. Follow the repository's security policy.
- Do not modify code, bump versions, or switch branches without user approval.

## Workflow

1. Read `git status -sb` and the app's `MARKETING_VERSION`. Check that `engines/pi-mobile/dist/` contains `engine.js`, `index.html`, and `quickjs.wasm` before building.
2. Run `./scripts/distribute.sh`. It uses the locked Bundler gems, not system Fastlane. Optional overrides: `export_method:`, `output_name:`, and `path:`. `path:` skips the build and uploads an existing IPA checked against the app bundle ID. The default IPA is `build/ios/LearnBook/app-release.ipa`; relative paths resolve from the repository root.
3. Report the version, branch, `Diawi link:`, and `Diawi QR:`. On failure, report the exact non-secret error and do not retry blindly.
