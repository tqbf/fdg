import SwiftUI

/// Clean centred placeholder shown when the corpus fails to load — one icon,
/// one line, one CTA (pick a file). Toolbar/secondary UI is hidden by the
/// content view while this is up (progressive disclosure).
struct LabEmptyStateView: View {
    let message: String
    let onPickFile: () -> Void
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "point.3.connected.trianglepath.dotted")
                .font(.system(size: 44, weight: .regular))
                .foregroundStyle(.secondary)

            Text("Couldn’t load the corpus")
                .font(.title3.weight(.semibold))

            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            HStack(spacing: 12) {
                Button("Choose genres.json…", action: onPickFile)
                    .buttonStyle(.borderedProminent)
                Button("Retry", action: onRetry)
                    .buttonStyle(.bordered)
            }
            .padding(.top, 4)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
