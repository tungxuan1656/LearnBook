import SwiftUI

struct AboutView: View {
    var body: some View {
        Form {
            Section {
                VStack(spacing: 10) {
                    Image(systemName: "books.vertical.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(DesignTokens.accent)
                    Text(SettingsView.appDisplayName)
                        .font(.title2.weight(.semibold))
                    Text(SettingsView.appVersionSummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }

            Section(String(
                localized: "settings.about.introHeader", defaultValue: "About",
                bundle: L10n.bundle, locale: L10n.locale
            )) {
                Text(
                    String(
                        localized: "settings.about.description",
                        defaultValue: """
                        LearnBook is an offline-first EPUB and PDF reader for iPhone, iPad, and Mac with a \
                        per-book AI study assistant that helps you ask questions, analyze chapters, and \
                        practice recall while respecting your reading progress.
                        """,
                        bundle: L10n.bundle, locale: L10n.locale
                    )
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }

            Section(String(
                localized: "settings.about.privacyHeader", defaultValue: "Privacy",
                bundle: L10n.bundle, locale: L10n.locale
            )) {
                Text(
                    String(
                        localized: "settings.about.privacyDetail",
                        defaultValue: """
                        Your book library, reading progress, and study sessions stay locally on your device. \
                        API keys are protected in Apple Keychain and sent only to the AI provider you \
                        configure when you send a question.
                        """,
                        bundle: L10n.bundle, locale: L10n.locale
                    )
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(String(localized: "settings.more.about", defaultValue: "About",
                                bundle: L10n.bundle, locale: L10n.locale))
    }
}
