# LearnBook

LearnBook is a local-first EPUB and PDF study reader for iPhone, iPad, and Mac. Import the books and papers you already have, search them offline, and keep highlights and notes alongside your reading. When you want help with a passage or practice with a topic, connect your own AI provider.

LearnBook supports English and Vietnamese and runs on iOS, iPadOS, and macOS 26.0 or later. Without a stored choice, the app uses your first supported system language (falling back to English), and you can switch languages anytime in Settings → Language.

<p>
  <img src="docs/assets/screenshots/epub-highlight.png" width="300" alt="LearnBook's EPUB reader displaying a highlighted passage from Down the Rabbit-Hole.">
  <img src="docs/assets/screenshots/learn-knowledge-check.png" width="300" alt="LearnBook shows a correct answer in the lesson history and a new question about the opening of Alice's Adventures in Wonderland.">
</p>

*Reading and studying a Chapter I excerpt from [Alice's Adventures in Wonderland](https://www.gutenberg.org/ebooks/11) by Lewis Carroll. The Learn screenshot was captured using a local mock AI server; LearnBook does not include an offline AI demo.*

[Features](#feature-checklist) · [Read your first book](#read-your-first-book) · [How Learn works](#how-learn-works) · [Set up AI](#set-up-ai) · [Listen to an EPUB](#listen-to-an-epub) · [Troubleshooting](#troubleshooting) · [Build from source](#build-from-source) · [Changelog](CHANGELOG.md)

## Feature Checklist

- [x] **Offline library:** Import DRM-free EPUBs and password-free PDFs, search the text, and resume where you left off.
- [x] **Reader and notes:** Customize EPUB appearance, highlight or annotate selectable text, and export annotations as Markdown.
- [x] **Chat:** Ask about passages or attached books, open source citations, and use Spoiler Guard to limit access to unread sections.
- [x] **Learn and Practice:** Review an adaptive lesson plan, answer one question at a time, try separate exercises, and save concepts locally in the Knowledge Library.
- [x] **Your AI provider:** Connect a hosted or self-hosted OpenAI-compatible endpoint for Chat, Learn, and Practice.
- [x] **EPUB Read Aloud:** Follow the transcript while a separately configured VieNeu-TTS server reads Vietnamese text aloud.
- [x] **English and Vietnamese:** Switch the interface language in Settings on iPhone, iPad, and Mac.

Cloud sync, OCR for scanned PDFs, and PDF Read Aloud are not included. See the [roadmap](tasks/index.md) for follow-up work.

## Read Your First Book

On iPhone or iPad, download the IPA from [GitHub Releases](https://github.com/tungxuan1656/LearnBook/releases/latest) and follow the sideloading instructions there. On Mac, [build and run LearnBook from source](#build-from-source). You don't need an account, API key, or network connection to read, search, and take notes once your file is on the device.

1. Open **Library** and tap **+** to import a DRM-free EPUB or a PDF that doesn't require a password. To follow the screenshots, download the EPUB edition of [Alice's Adventures in Wonderland](https://www.gutenberg.org/ebooks/11) and open Chapter I, **Down the Rabbit-Hole**, from the table of contents.
2. Open the book and use the search button to find a passage. For EPUB, use **Reading Appearance** to change the font, size, spacing, or theme. PDFs keep their original page layout.
3. Select text and choose **Highlight** or **Note**. Use **Notes & Highlights** to revisit passages or export your annotations as Markdown. LearnBook leaves the original file unchanged.

## How Learn Works

Inspired by [LearnHarness](https://github.com/amosblomqvist/learnharness), Learn turns a book, passage, or topic into a lesson that adapts to your answers. Use **Chat** for a quick explanation or discussion; use **Learn** to work toward a goal one question at a time. Chat, Learn, and adaptive Practice all require a [configured AI provider](#set-up-ai).

1. **Check what you know.** Learn asks a diagnostic question before explaining the answer. You can rate your confidence or say you don't know yet.
2. **Review the plan.** Learn proposes topics and their prerequisites based on your answers. Approve the plan or ask for changes before the lesson begins.
3. **Predict, explain, and check.** Try a prediction, then get a short explanation with book references where relevant. Check your understanding by choosing an answer or recalling it in your own words.
4. **Clear up misunderstandings or move on.** If an answer is wrong or uncertain, Learn can explain the gap and check it again with a different example. When you're ready, it moves on and asks you to apply the idea in a new context.

Resume where you left off, start a separate **Practice** exercise with hints, or save a concept to your local **Knowledge Library** for later review. [More about Learn, Practice, and Knowledge](docs/learnbook/product/learnharness.md).

## Set Up AI

LearnBook connects to an OpenAI-compatible provider you configure. You can use OpenAI directly or a compatible hosted or self-hosted server.

1. Go to **Settings → AI Configuration**. Open the existing **OpenAI** entry (`https://api.openai.com`) or choose **Add Provider → Custom**. For example, a compatible server on the same Mac can use `http://localhost:11434/v1`. From an iPhone, use the server's reachable private LAN IP instead of `localhost`. AI accepts HTTP only on loopback or private LAN IPv4; public endpoints and Tailscale IPs require HTTPS.
2. Enter an API key if required and tap **Fetch Models from /models**. If your provider gives you a complete chat endpoint instead of a base URL, enable **Use exact request URL**, enter that full URL, and add the model ID manually. Choose **Test Connection** to check the configuration with a model.
3. Return to **AI Configuration** and select the provider and **Active Model** under **In Use**.
4. Open the AI assistant from the reader, or choose **Ask AI** on a saved highlight. Try asking *What makes Alice follow the White Rabbit in Chapter I?* Review the destination before agreeing to send. Tap a source citation to preview the passage without losing your place. **Spoiler Guard** limits book access to what you've read by default.

Use **Chat** to discuss a passage, **Learn** for a guided lesson, and **Practice** to work through a separate exercise. LearnBook has no built-in speech-to-text (STT); you can use system Dictation to enter a question where your keyboard supports it. See the [AI study spec](docs/learnbook/product/ai-study-agent.md#4-models--providers-openai-compatible-byok--self-hosted).

<img src="docs/assets/screenshots/ipad-pdf-chat.png" width="760" alt="LearnBook on iPad with a PDF excerpt next to Chat and a tappable Page 1 citation.">

*PDF reading and Chat on iPad. The PDF is a reading sample made from the same Project Gutenberg text. The reply came from a local mock server; the Page 1 citation came from LearnBook reading the attached PDF.*

## Listen to an EPUB

**Read Aloud** uses Vietnamese text-to-speech (TTS) for EPUB. It does not read PDFs or use Apple's built-in voices. Set up a [VieNeu-TTS server](https://github.com/pnnbao97/VieNeu-TTS) separately and use a Vietnamese EPUB to try it. No AI chat provider is needed.

1. Go to **Settings → Read Aloud**. Use `http://localhost:18190/v1` if the server runs on the same device as LearnBook, or use your server's numeric IPv4 address on a private Tailscale network (`100.64.0.0/10`), for example `http://100.101.102.103:18190/v1`. Read Aloud does not accept ordinary LAN addresses, hostnames other than `localhost`, HTTPS, or HTTP proxies.
2. Enter the TTS API key if the server requires one. Tap **Test Connection**, then choose a voice from the returned list.
3. Open an EPUB, tap the speaker in the reader header, and press **Play**. Approve the destination on first playback. The transcript follows the audio so you can see where you are in the chapter.

See the [Read Aloud technical spec](docs/learnbook/product/epub-read-aloud.md) for connection requirements and playback behavior.

## Troubleshooting

| What you see | What to check |
| --- | --- |
| **No models loaded** | Check the Base URL and key, then fetch models again. Add the exact model ID manually if the server has no `/models` endpoint or you use **Use exact request URL**. |
| **PDF opens but search or highlighting doesn't work** | An image-only scan has no searchable text layer. LearnBook does not run OCR; use a PDF with selectable text. |
| **Read Aloud cannot connect** | On a remote setup, check that both devices are connected to your private Tailscale network, confirm the server address and port, then retry **Test Connection**. A desktop's `localhost` is not reachable as `localhost` from an iPhone. |

## What Stays on Your Device

Reading, search, and annotations work without an account, network connection, or API key. LearnBook stores your library and study history locally and does not sync them across devices.

AI features require a configured OpenAI-compatible endpoint, either hosted or self-hosted. After you approve the destination, AI requests can send your questions, relevant book excerpts, and conversation context to that provider. EPUB Read Aloud sends the text it needs to synthesize to the VieNeu-TTS server you configure, with separate consent. API keys are stored in Apple Keychain. See [Security](SECURITY.md) for the data boundaries.

## Build From Source

On a Mac with Xcode 26 or later and Node.js 22.19.0 or later, run this from the repository root:

```sh
(cd engines/pi-mobile && npm ci && npm run build)
open apps/LearnBook.xcodeproj
```

- **Quick try (Simulator):** Select the `LearnBook` scheme, choose an installed iPhone or iPad simulator running OS 26 or later, and click **Run**. If none are installed, download an iOS simulator runtime in Xcode Settings. You don't need a signing team or the release upload tools.
- **Mac or physical device:** Choose **My Mac** or a connected iPhone/iPad in Xcode. For a signed build, select your Apple development team under the LearnBook target's **Signing & Capabilities**. Follow Xcode's provisioning instructions for your device. Keep the project's bundle ID and entitlements in shared source. An unsigned Mac build is a build check, not a way to verify provider keys in Keychain.

Xcode copies the generated study engine into the app; the app does not run Node.js. [Live AI provider checks](docs/learnbook/product/ai-study-agent.md#6-acceptance) and [signed-device Read Aloud checks](docs/learnbook/product/epub-read-aloud.md#release-gates) are still pending.

### Run the Checks

These checks are for contributors; they are not required to try the app. With [Homebrew](https://brew.sh/) installed, run `bash scripts/setup.sh` to install SwiftLint, download the [pinned SwiftFormat version](scripts/swiftformat.version) into `.tools/`, and configure the Git hook. Then run:

- `./init.sh --quick` checks Swift formatting and lint. The pre-commit hook runs the same check when you stage app or test Swift files.
- `./init.sh` also checks the engine and builds iPhone, iPad, and unsigned macOS, then runs the iPhone simulator tests. The default destinations are **iPhone 17 Pro (iOS 26.5)** and **iPad (iOS 26.2)**.

Use `xcrun simctl list devices available` to find your installed simulators. If the defaults aren't installed, set `IPHONE_DEST` and `IPAD_DEST` to their Xcode destination strings. Both devices can use the same iOS runtime. For example:

```sh
IPHONE_DEST='platform=iOS Simulator,id=<iPhone UUID>' \
IPAD_DEST='platform=iOS Simulator,id=<iPad UUID>' ./init.sh
```

[GitHub Actions](.github/workflows/checks.yml) builds and tests the study engine and checks Swift formatting and lint. Run the full local check for platform builds and simulator tests.

## Project Documentation

- [Product overview](docs/learnbook/product/overview.md) and [library and reading spec](docs/learnbook/product/library-and-reading.md)
- [Architecture](ARCHITECTURE.md), [security](SECURITY.md), and [roadmap](tasks/index.md)

## Credits and License

LearnBook's Learn mode was inspired by [LearnHarness](https://github.com/amosblomqvist/learnharness) by Amos Blomqvist. Its study engine uses [Pi](https://github.com/earendil-works/pi), and parts of the native engine integration are adapted from [pi-ios](https://github.com/Reindeer-AI/pi-ios) by Reindeer AI.

Copyright (c) 2026 Tung Doan. LearnBook's original code is licensed under the [Apache License 2.0](LICENSE). The license permits commercial use and redistribution under its terms. [Third-party components and bundled fonts](THIRD_PARTY_NOTICES.md) retain their own licenses.
