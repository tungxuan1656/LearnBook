import SwiftUI

struct ReadAloudSettingsView: View {
    private let settings = ReadAloudSettings.shared
    @State private var endpoint = ""
    @State private var replaceKey = false
    @State private var key = ""
    @State private var showAPIKey = false
    @State private var voices: [VieNeuVoice] = []
    @State private var probe: Task<Void, Never>?
    @State private var status: String?
    @State private var succeeded = false
    @State private var keyPromptRevision: Int?
    @State private var showKeyPrompt = false
    @State private var baselineRevision = 0
    @State private var baselineEndpoint = ""

    var body: some View {
        Form {
            Section {
                TextField(
                    String(localized: "readAloud.settings.url", defaultValue: "VieNeu-TTS URL",
                           bundle: L10n.bundle, locale: L10n.locale),
                    text: $endpoint,
                    prompt: Text(verbatim: "http://localhost:18190/v1")
                )
                #if os(iOS)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                #endif
                .autocorrectionDisabled()
                Toggle(
                    String(localized: "readAloud.settings.changeKey", defaultValue: "Change or Clear API Key",
                           bundle: L10n.bundle, locale: L10n.locale),
                    isOn: $replaceKey
                )
                if replaceKey {
                    apiKeyField
                }
                if let destination = try? VieNeuDestination(endpoint) {
                    Text(verbatim: destination.origin.absoluteString)
                        .foregroundStyle(.secondary)
                    if destination == settings.destination, settings.values.usesKey, !replaceKey {
                        Text(String(localized: "readAloud.settings.keySaved", defaultValue: "API key saved.",
                                    bundle: L10n.bundle, locale: L10n.locale))
                            .foregroundStyle(.secondary)
                    }
                }
            } footer: {
                Text(String(
                    localized: "readAloud.settings.tailnetHint",
                    defaultValue: "Use localhost to test on this device or Tailscale for a remote server.",
                    bundle: L10n.bundle, locale: L10n.locale
                ))
            }
            Section {
                if baselineRevision != settings.configurationRevision {
                    Text(String(
                        localized: "readAloud.settings.conflict",
                        defaultValue: "Settings were changed in another window.",
                        bundle: L10n.bundle, locale: L10n.locale
                    ))
                    Button(String(
                        localized: "readAloud.settings.reload", defaultValue: "Reload Settings",
                        bundle: L10n.bundle, locale: L10n.locale
                    )) {
                        resetDraft()
                    }
                }
                Button(String(
                    localized: "readAloud.settings.check", defaultValue: "Test Connection",
                    bundle: L10n.bundle, locale: L10n.locale
                )) {
                    checkConnection()
                }
                .disabled(baselineRevision != settings.configurationRevision)
                Button(String(
                    localized: "readAloud.settings.refresh", defaultValue: "Refresh Voices",
                    bundle: L10n.bundle, locale: L10n.locale
                )) {
                    discover(checkHealth: false)
                }
                .disabled(!canDiscover)
                if probe != nil {
                    ProgressView()
                }
                if settings.values.obsoleteKeyAccount != nil {
                    Text(verbatim: readAloudErrorMessage(VieNeuError.keyCleanupFailed)).foregroundStyle(Color.red)
                } else if let status {
                    Text(verbatim: status).foregroundStyle(succeeded ? Color.secondary : Color.red)
                }
                if !voices.isEmpty {
                    voicePicker
                } else if let name = settings.values.voiceName {
                    LabeledContent(
                        String(localized: "readAloud.settings.voice", defaultValue: "Voice",
                               bundle: L10n.bundle, locale: L10n.locale),
                        value: name
                    )
                }
            }
            .disabled(probe != nil)
        }
        .formStyle(.grouped)
        .navigationTitle(String(localized: "readAloud.title", defaultValue: "Read Aloud",
                                bundle: L10n.bundle, locale: L10n.locale))
        .onAppear { resetDraft() }
        .onDisappear { cancelProbe() }
        .onChange(of: endpoint) {
            if hasDraftEdits {
                cancelProbe()
            }
        }
        .onChange(of: replaceKey) {
            if !replaceKey {
                key = ""
                showAPIKey = false
            }
            if hasDraftEdits {
                cancelProbe()
            }
        }
        .onChange(of: key) {
            if hasDraftEdits {
                cancelProbe()
            }
        }
        .onChange(of: settings.configurationRevision) {
            guard baselineRevision != settings.configurationRevision else { return }
            cancelProbe()
            if !hasDraftEdits {
                resetDraft()
            }
        }
        .alert(
            String(localized: "readAloud.settings.keyConsentTitle", defaultValue: "Send API Key over HTTP?",
                   bundle: L10n.bundle, locale: L10n.locale),
            isPresented: $showKeyPrompt
        ) {
            Button(String(
                localized: "readAloud.cancel", defaultValue: "Cancel",
                bundle: L10n.bundle, locale: L10n.locale
            ), role: .cancel) {}
            Button(String(
                localized: "readAloud.confirm", defaultValue: "Agree",
                bundle: L10n.bundle, locale: L10n.locale
            )) {
                guard keyPromptRevision == settings.configurationRevision, canDiscover else { return }
                settings.confirmHTTP(key: true, text: false)
                runDiscovery(checkHealth: checkHealthAfterConfirmation)
            }
        } message: {
            Text(keyDisclosure)
        }
    }

    @State private var checkHealthAfterConfirmation = false

    private var apiKeyField: some View {
        let title = String(localized: "readAloud.settings.key", defaultValue: "API key (leave blank if unused)",
                           bundle: L10n.bundle, locale: L10n.locale)
        return HStack(spacing: 8) {
            Group {
                if showAPIKey {
                    TextField(title, text: $key)
                } else {
                    SecureField(title, text: $key)
                }
            }
            #if os(iOS)
            .textInputAutocapitalization(.never)
            #endif
            .autocorrectionDisabled()

            Button {
                showAPIKey.toggle()
            } label: {
                Image(systemName: showAPIKey ? "eye.slash" : "eye")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                showAPIKey
                    ? String(localized: "settings.ai.hideKey", defaultValue: "Hide API key",
                             bundle: L10n.bundle, locale: L10n.locale)
                    : String(localized: "settings.ai.showKey", defaultValue: "Show API key",
                             bundle: L10n.bundle, locale: L10n.locale)
            )
        }
    }

    private var hasDraftEdits: Bool {
        endpoint != baselineEndpoint || replaceKey
    }

    private var canDiscover: Bool {
        !hasDraftEdits && baselineRevision == settings.configurationRevision && settings.destination != nil
    }

    private var keyDisclosure: String {
        let destination = settings.destination?.origin.absoluteString ?? ""
        return String(
            localized: "readAloud.settings.keyConsent",
            defaultValue: "Your API key will be sent over HTTP to \(destination). If using a remote server, verify your Tailscale network.",
            bundle: L10n.bundle, locale: L10n.locale
        )
    }

    private var voicePicker: some View {
        let title = String(localized: "readAloud.settings.voice", defaultValue: "Voice",
                           bundle: L10n.bundle, locale: L10n.locale)
        return Picker(title, selection: Binding(
            get: { settings.values.voiceID },
            set: { id in
                guard settings.configurationRevision == baselineRevision else { return }
                settings.selectVoice(voices.first { $0.id == id })
                baselineRevision = settings.configurationRevision
            }
        )) {
            Text(String(localized: "readAloud.settings.chooseVoice", defaultValue: "Choose Voice",
                        bundle: L10n.bundle, locale: L10n.locale))
                .tag(nil as String?)
            ForEach(voices) { voice in
                Text(verbatim: voice.name).tag(Optional(voice.id))
            }
        }
    }
}

private extension ReadAloudSettingsView {
    func resetDraft() {
        baselineEndpoint = settings.destination?.origin.absoluteString ?? ""
        endpoint = baselineEndpoint
        replaceKey = false
        key = ""
        showAPIKey = false
        baselineRevision = settings.configurationRevision
        cancelProbe()
    }

    func cancelProbe() {
        probe?.cancel()
        probe = nil
        status = nil
        showKeyPrompt = false
        keyPromptRevision = nil
        voices = []
    }

    func checkConnection() {
        guard settings.configurationRevision == baselineRevision else { return }
        do {
            let destination = try VieNeuDestination(endpoint)
            try settings.save(destination, key: replaceKey ? key : nil)
            resetDraft()
            discover(checkHealth: true)
        } catch {
            if baselineRevision != settings.configurationRevision {
                resetDraft()
            }
            succeeded = false
            status = readAloudErrorMessage(error)
        }
    }

    func discover(checkHealth: Bool) {
        guard canDiscover else { return }
        if settings.values.usesKey, !settings.values.keyConfirmed {
            keyPromptRevision = baselineRevision
            checkHealthAfterConfirmation = checkHealth
            showKeyPrompt = true
        } else {
            runDiscovery(checkHealth: checkHealth)
        }
    }

    func runDiscovery(checkHealth: Bool) {
        guard canDiscover, let destination = settings.destination else { return }
        let revision = settings.configurationRevision
        status = nil
        probe = Task {
            defer {
                if !Task.isCancelled {
                    probe = nil
                }
            }
            do {
                let key = try settings.credential()
                if checkHealth {
                    try await VieNeuClient.shared.checkHealth(at: destination)
                }
                try Task.checkCancellation()
                guard canDiscover, settings.configurationRevision == revision else { return }
                let discovered = try await VieNeuClient.shared.voices(at: destination, key: key)
                try Task.checkCancellation()
                guard canDiscover, settings.configurationRevision == revision else { return }
                voices = discovered
                let selectedID = settings.values.voiceID
                let selection = discovered.first { $0.id == selectedID }
                settings.selectVoice(selection)
                baselineRevision = settings.configurationRevision
                succeeded = !discovered.isEmpty
                if discovered.isEmpty {
                    status = readAloudErrorMessage(VieNeuError.noVoices)
                } else if selectedID != nil, selection == nil {
                    status = String(
                        localized: "readAloud.settings.voiceRemoved",
                        defaultValue: "The selected voice is no longer available. Please choose another voice.",
                        bundle: L10n.bundle, locale: L10n.locale
                    )
                } else {
                    status = String(
                        localized: "readAloud.settings.voicesReady", defaultValue: "Voice list loaded.",
                        bundle: L10n.bundle, locale: L10n.locale
                    )
                }
            } catch {
                guard !Task.isCancelled, canDiscover, settings.configurationRevision == revision else { return }
                succeeded = false
                status = readAloudErrorMessage(error)
            }
        }
    }
}

func readAloudErrorMessage(_ error: any Error) -> String {
    guard let vieNeuError = error as? VieNeuError else {
        return String(
            localized: "readAloud.error.settings",
            defaultValue: "Unable to use Read Aloud settings. Please check Settings.",
            bundle: L10n.bundle, locale: L10n.locale
        )
    }
    return readAloudVieNeuErrorMessage(vieNeuError)
}

private func readAloudVieNeuErrorMessage(_ error: VieNeuError) -> String {
    // swiftlint:disable switch_case_alignment
    switch error {
        case .invalidEndpoint:
            String(
                localized: "readAloud.error.url",
                defaultValue: "Enter an HTTP URL using localhost or your VieNeu-TTS server's Tailscale IPv4 address.",
                bundle: L10n.bundle, locale: L10n.locale
            )
        case .unauthorized:
            String(localized: "readAloud.error.auth", defaultValue: "Authentication failed. Please check your API key.",
                   bundle: L10n.bundle, locale: L10n.locale)
        case .endpointNotFound:
            String(localized: "readAloud.error.endpoint", defaultValue: "VieNeu-TTS API not found at this address.",
                   bundle: L10n.bundle, locale: L10n.locale)
        case .invalidRequest:
            String(
                localized: "readAloud.error.request",
                defaultValue: "Invalid request. Check your VieNeu-TTS configuration.",
                bundle: L10n.bundle,
                locale: L10n.locale
            )
        case .temporarilyUnavailable:
            String(localized: "readAloud.error.busy",
                   defaultValue: "VieNeu-TTS is busy or responded too slowly. Please try again.",
                   bundle: L10n.bundle, locale: L10n.locale)
        case .noVoices:
            String(
                localized: "readAloud.error.noVoices",
                defaultValue: "No voices available on the server. Check your VieNeu-TTS configuration.",
                bundle: L10n.bundle, locale: L10n.locale
            )
        case .invalidAudio:
            String(localized: "readAloud.error.audio", defaultValue: "Unable to play audio from VieNeu-TTS.",
                   bundle: L10n.bundle, locale: L10n.locale)
        case .invalidResponse, .responseTooLarge:
            String(localized: "readAloud.error.response", defaultValue: "VieNeu-TTS response is invalid or too large.",
                   bundle: L10n.bundle, locale: L10n.locale)
        case .proxyBlocked:
            String(
                localized: "readAloud.error.proxy",
                defaultValue: "VieNeu-TTS requires a direct connection. Check your proxy and Tailscale configuration.",
                bundle: L10n.bundle, locale: L10n.locale
            )
        case .keyCleanupFailed:
            String(
                localized: "readAloud.error.keyCleanup",
                defaultValue: "Could not remove the old API key from Keychain. Tap Test Connection to try again.",
                bundle: L10n.bundle, locale: L10n.locale
            )
        case .unreachable:
            String(
                localized: "readAloud.error.connection",
                defaultValue: """
                Unable to connect. Check the address, port, and Tailscale network if using a remote server.
                """,
                bundle: L10n.bundle, locale: L10n.locale
            )
    }
    // swiftlint:enable switch_case_alignment
}
