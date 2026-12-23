# Third-Party Notices

The [LearnBook license](LICENSE) applies only to original LearnBook material. The components below keep their upstream copyrights and licenses.

## App and Engine

[Full license texts and copyright notices](apps/LearnBook/Resources/Licenses/LearnBook-ThirdPartyLicenses.txt) are also packaged in `LearnBook.app`.

| Component | License | Use |
| --- | --- | --- |
| [Pi 1.10.0](https://github.com/earendil-works/pi/tree/23b38e60d3506a7fefc2b31db65e680f4d7a8350) | MIT | Bundled `@earendil-works/chord`, `pi-ai`, `pi-codemode`, `pi-durable`, `pi-schema`, and `pi-telemetry` packages. |
| [pi-ios](https://github.com/Reindeer-AI/pi-ios/tree/5cc3b7f2a12d5e8daa14cc6e27f0f22e638526fe) | MIT | The engine bridge adapts code from `engine/src/bridge.ts`, `engine/src/net.ts`, and `engine/src/storage.ts`. LearnBook does not include the pi-ios app or its vendored executables. |
| [SwiftSoup 2.14.8](https://github.com/scinfu/SwiftSoup/tree/73399b41161da90a1b1644b04cdd84d2ad2b7679) and [ZIPFoundation 0.9.21](https://github.com/weichsel/ZIPFoundation/tree/e7048f0569f0ba37df26f8357f560b9d25e9a284) | MIT | Native EPUB parsing and archive reading. |
| [OpenAI SDK](https://www.npmjs.com/package/openai/v/7.59.0) | Apache-2.0 | Bundled JavaScript client code. |
| [partial-json](https://www.npmjs.com/package/partial-json/v/0.1.7) and [TypeBox](https://www.npmjs.com/package/typebox/v/1.3.27) | MIT | Bundled JavaScript dependencies. |
| [quickjs-wasi 3.6.2](https://github.com/vercel-labs/quickjs-wasi/tree/5a7a0eeda87c99542f8cf3095b6d61ecfa755977) and [QuickJS-NG 0.17.0](https://github.com/quickjs-ng/quickjs/tree/6d46d07d04041b40f4f49eaa7fdebe44c314c699) | MIT | JavaScript wrapper and the engine compiled into `quickjs.wasm`. |
| [WASI SDK 32](https://github.com/WebAssembly/wasi-sdk/tree/wasi-sdk-32) runtime components | Various | The Wasm build uses wasi-libc and LLVM compiler runtime components. The full notices include their upstream terms. |
| [Be Vietnam Pro, Google Sans, Inter, Lora, Merriweather, Noto Sans, and Noto Serif](https://github.com/google/fonts/tree/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl) | OFL-1.1 | Fonts bundled for reading. The Lora and Merriweather notices include Reserved Font Names. |

When changing shipped dependencies or fonts, use the exact upstream notices for the new artifacts. Review `engines/pi-mobile/dist/bundle-manifest.json` for the engine package list after rebuilding.

## Repository Tooling

[Agent skill licenses](.agents/ThirdPartyLicenses.txt) cover the vendored skills under `.agents/skills/`. These skills are not included in the app.

## Design Reference

[LearnHarness](https://github.com/amosblomqvist/learnharness) by Amos Blomqvist (AGPL-3.0-only) is a reference for LearnBook's teaching workflow. It is not a runtime dependency.
