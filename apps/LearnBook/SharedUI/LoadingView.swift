import SwiftUI

struct LoadingView: View {
    var message: String?
    var isBlocking: Bool = false

    private var resolvedMessage: String {
        message ?? String(localized: "common.loading", defaultValue: "Loading...",
                          bundle: L10n.bundle, locale: L10n.locale)
    }

    var body: some View {
        ZStack {
            if isBlocking {
                Color.black.opacity(0.1)
                    .ignoresSafeArea()
            }
            VStack(spacing: DesignTokens.spacing12) {
                ProgressView()
                    .scaleEffect(1.2)
                    .tint(DesignTokens.accent)
                Text(resolvedMessage)
                    .font(.footnote)
                    .foregroundStyle(DesignTokens.muted)
            }
            .padding(DesignTokens.spacing24)
            .background(DesignTokens.surface)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusLarge))
            .shadow(color: .black.opacity(0.1), radius: 12)
        }
        .accessibilityLabel(resolvedMessage)
    }
}

extension View {
    func loadingOverlay(
        isLoading: Bool,
        message: String? = nil
    ) -> some View {
        overlay {
            if isLoading {
                LoadingView(message: message, isBlocking: true)
            }
        }
    }
}
