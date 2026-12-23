import SwiftUI
#if os(macOS)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

struct AIProviderDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: AISettingsViewModel
    let providerId: String

    @FocusState private var focusedField: Field?
    @State private var copiedURL = false
    @State private var showModelsList = false

    private enum Field: Hashable {
        case name
        case apiKey
        case baseURL
        case manualModel
    }

    private var provider: AIProviderConfig? {
        viewModel.providers.first { $0.id == providerId }
    }

    var body: some View {
        Form {
            if let error = viewModel.errorMessage {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            if let provider {
                generalInfoSection
                connectionSection
                modelsSection(provider: provider)
                connectionTestSection(provider: provider)
                deleteSection(provider: provider)
            }
        }
        .navigationTitle(provider?.name ?? String(
            localized: "settings.ai.providerDetailTitle", defaultValue: "Provider",
            bundle: L10n.bundle, locale: L10n.locale
        ))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear {
            viewModel.selectProvider(id: providerId)
        }
        .onDisappear {
            viewModel.flushCurrentDrafts()
        }
        .onChange(of: focusedField) { previous, _ in
            if previous == .apiKey {
                viewModel.commitDraftAPIKey(forProviderId: providerId)
            } else if previous == .name {
                viewModel.commitSelectedProviderName()
            } else if previous == .baseURL {
                viewModel.commitSelectedProviderEdits()
            }
        }
    }
}

private extension AIProviderDetailView {
    var selectedPresetId: String {
        let current = viewModel.draftBaseURL.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let openAIBase = AIProviderPreset.openAI.baseUrl.lowercased()
        let isOpenAI = current == openAIBase || current == "\(openAIBase)/v1"
        return isOpenAI ? AIProviderPreset.openAI.id : AIProviderPreset.custom.id
    }

    var generalInfoSection: some View {
        Section {
            Picker(
                String(localized: "settings.ai.providerType", defaultValue: "Type",
                       bundle: L10n.bundle, locale: L10n.locale),
                selection: Binding<String>(
                    get: { selectedPresetId },
                    set: { presetId in
                        focusedField = nil
                        if let preset = AIProviderPreset.all.first(where: { $0.id == presetId }) {
                            viewModel.applyPreset(preset)
                        }
                    }
                )
            ) {
                ForEach(AIProviderPreset.all) { preset in
                    Text(preset.name).tag(preset.id)
                }
            }
            .pickerStyle(.segmented)

            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "settings.ai.providerName", defaultValue: "Provider Name",
                            bundle: L10n.bundle, locale: L10n.locale))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField(
                    String(localized: "settings.ai.serverName", defaultValue: "e.g., Personal OpenAI, Mac Ollama",
                           bundle: L10n.bundle, locale: L10n.locale),
                    text: $viewModel.draftName
                )
                .focused($focusedField, equals: .name)
                .onSubmit { viewModel.commitSelectedProviderName() }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "settings.ai.baseURLLabel", defaultValue: "Base URL",
                            bundle: L10n.bundle, locale: L10n.locale))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("https://api.openai.com", text: $viewModel.draftBaseURL)
                #if os(iOS)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                #endif
                    .focused($focusedField, equals: .baseURL)
                    .onSubmit { viewModel.commitSelectedProviderEdits() }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "settings.ai.apiKeyLabel", defaultValue: "API Key",
                            bundle: L10n.bundle, locale: L10n.locale))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Group {
                        if viewModel.showAPIKey {
                            TextField("sk-...", text: $viewModel.draftAPIKey)
                        } else {
                            SecureField("sk-...", text: $viewModel.draftAPIKey)
                        }
                    }
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    #endif
                    .focused($focusedField, equals: .apiKey)
                    .onSubmit { viewModel.commitDraftAPIKey(forProviderId: providerId) }

                    Button {
                        viewModel.showAPIKey.toggle()
                    } label: {
                        Image(systemName: viewModel.showAPIKey ? "eye.slash" : "eye")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(
                        viewModel.showAPIKey
                            ? String(localized: "settings.ai.hideKey", defaultValue: "Hide API key",
                                     bundle: L10n.bundle, locale: L10n.locale)
                            : String(localized: "settings.ai.showKey", defaultValue: "Show API key",
                                     bundle: L10n.bundle, locale: L10n.locale)
                    )
                }
            }

            Toggle(
                String(localized: "settings.ai.requiresKey", defaultValue: "Requires API Key",
                       bundle: L10n.bundle, locale: L10n.locale),
                isOn: $viewModel.draftRequiresAPIKey
            )
            .onChange(of: viewModel.draftRequiresAPIKey) { _, _ in
                viewModel.commitSelectedProviderEdits()
            }
        } header: {
            Text(String(localized: "settings.ai.generalInfoHeader", defaultValue: "Provider Info",
                        bundle: L10n.bundle, locale: L10n.locale))
        } footer: {
            Text(
                String(
                    localized: "settings.ai.keychainFooter",
                    defaultValue: "API keys are stored securely in Apple Keychain on this device.",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            )
        }
    }

    var connectionSection: some View {
        Section {
            Toggle(isOn: $viewModel.draftUseExactRequestURL) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(localized: "settings.ai.exactURLTitle", defaultValue: "Use exact request URL",
                                bundle: L10n.bundle, locale: L10n.locale))
                    Text(
                        String(
                            localized: "settings.ai.exactURLSubtitle",
                            defaultValue: "Do not append /v1, /chat/completions, or /models automatically.",
                            bundle: L10n.bundle, locale: L10n.locale
                        )
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
            .onChange(of: viewModel.draftUseExactRequestURL) { _, _ in
                viewModel.commitSelectedProviderEdits()
            }

            finalRequestURLRow
        } header: {
            Text(String(localized: "settings.ai.connectionHeader", defaultValue: "Connection",
                        bundle: L10n.bundle, locale: L10n.locale))
        }
    }

    func connectionTestSection(provider: AIProviderConfig) -> some View {
        Section {
            if !provider.models.isEmpty {
                Picker(
                    String(localized: "settings.ai.testModel", defaultValue: "Test Model",
                           bundle: L10n.bundle, locale: L10n.locale),
                    selection: $viewModel.selectedTestModelId
                ) {
                    Text(
                        String(
                            localized: "settings.ai.autoSelectFirstModel",
                            defaultValue: "Auto-select first model",
                            bundle: L10n.bundle, locale: L10n.locale
                        )
                    )
                    .tag(String?.none)
                    ForEach(provider.models) { model in
                        Text(model.id).tag(String?.some(model.id))
                    }
                }
            }

            testConnectionRow(hasModels: !provider.models.isEmpty)
            probeFeedbackRow(viewModel.testFeedback)
        } header: {
            Text(String(localized: "settings.ai.testConnection", defaultValue: "Test Connection",
                        bundle: L10n.bundle, locale: L10n.locale))
        }
    }

    var finalRequestURLRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(String(localized: "settings.ai.finalRequestURL", defaultValue: "Final Request URL",
                            bundle: L10n.bundle, locale: L10n.locale))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(
                    copiedURL
                        ? String(localized: "settings.ai.copied", defaultValue: "Copied",
                                 bundle: L10n.bundle, locale: L10n.locale)
                        : String(localized: "settings.ai.copy", defaultValue: "Copy",
                                 bundle: L10n.bundle, locale: L10n.locale)
                ) {
                    copyToPasteboard(viewModel.finalRequestURLPreview)
                    copiedURL = true
                    Task {
                        try? await Task.sleep(for: .seconds(1.5))
                        copiedURL = false
                    }
                }
                .font(.caption.weight(.medium))
                .buttonStyle(.borderless)
            }

            Text(viewModel.finalRequestURLPreview)
                .font(.caption.monospaced())
                .foregroundStyle(.primary)
                .textSelection(.enabled)
        }
    }

    func testConnectionRow(hasModels: Bool) -> some View {
        Button {
            focusedField = nil
            Task { await viewModel.testConnectionForSelectedProvider() }
        } label: {
            HStack {
                Label(
                    String(localized: "settings.ai.testConnection", defaultValue: "Test Connection",
                           bundle: L10n.bundle, locale: L10n.locale),
                    systemImage: "bolt.horizontal.circle"
                )
                Spacer()
                if viewModel.isTestingConnection {
                    ProgressView().controlSize(.small)
                }
            }
        }
        .disabled(!hasModels || viewModel.isTestingConnection)
    }

    @ViewBuilder
    func probeFeedbackRow(_ feedback: AISettingsViewModel.ProbeFeedback?) -> some View {
        if case let .success(message)? = feedback {
            Label(message, systemImage: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.green)
        } else if case let .failure(message)? = feedback {
            Label(message, systemImage: "xmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.red)
        }
    }

    func modelsSection(provider: AIProviderConfig) -> some View {
        Section {
            Button {
                focusedField = nil
                Task { await viewModel.fetchModelsForSelectedProvider() }
            } label: {
                HStack {
                    Label(
                        String(localized: "settings.ai.fetchModelsAction", defaultValue: "Fetch Models from /models",
                               bundle: L10n.bundle, locale: L10n.locale),
                        systemImage: "arrow.clockwise"
                    )
                    Spacer()
                    if viewModel.isFetchingModels {
                        ProgressView().controlSize(.small)
                    }
                }
            }
            .disabled(viewModel.isFetchingModels || viewModel.draftUseExactRequestURL)
            probeFeedbackRow(viewModel.fetchFeedback)

            manualModelInputRow
            loadedModelsRows(provider: provider)
        } header: {
            Text(String(localized: "settings.ai.modelsHeader", defaultValue: "Models",
                        bundle: L10n.bundle, locale: L10n.locale))
        }
    }

    var manualModelInputRow: some View {
        HStack(spacing: 8) {
            TextField(
                String(localized: "settings.ai.addModelPlaceholder", defaultValue: "Add model manually...",
                       bundle: L10n.bundle, locale: L10n.locale),
                text: $viewModel.draftManualModelId
            )
            #if os(iOS)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            #endif
            .focused($focusedField, equals: .manualModel)
            .onSubmit { _ = viewModel.addManualModelToSelectedProvider() }

            Button(String(localized: "common.add", defaultValue: "Add", bundle: L10n.bundle, locale: L10n.locale)) {
                _ = viewModel.addManualModelToSelectedProvider()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .disabled(viewModel.draftManualModelId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    @ViewBuilder
    func loadedModelsRows(provider: AIProviderConfig) -> some View {
        if provider.models.isEmpty {
            Text(
                String(
                    localized: "settings.ai.noModelsForProvider",
                    defaultValue: "No models yet. Fetch from /models or add a model manually.",
                    bundle: L10n.bundle, locale: L10n.locale
                )
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        } else {
            DisclosureGroup(
                String(
                    localized: "settings.ai.loadedModelsList",
                    defaultValue: "Models List (\(provider.models.count))",
                    bundle: L10n.bundle, locale: L10n.locale
                ),
                isExpanded: $showModelsList
            ) {
                ForEach(provider.models) { model in
                    HStack {
                        Text(model.id)
                            .font(.caption.monospaced())
                            .lineLimit(1)
                        Spacer()
                        Button(role: .destructive) {
                            viewModel.removeModel(modelId: model.id, fromProviderId: provider.id)
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    func deleteSection(provider: AIProviderConfig) -> some View {
        Section {
            Button(role: .destructive) {
                focusedField = nil
                viewModel.deleteProvider(id: provider.id)
                dismiss()
            } label: {
                HStack {
                    Spacer()
                    Label(
                        String(localized: "settings.ai.deleteProvider", defaultValue: "Delete Provider",
                               bundle: L10n.bundle, locale: L10n.locale),
                        systemImage: "trash"
                    )
                    .foregroundStyle(.red)
                    Spacer()
                }
            }
            .tint(.red)
        }
    }

    func copyToPasteboard(_ text: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #elseif canImport(UIKit)
        UIPasteboard.general.string = text
        #endif
    }
}
