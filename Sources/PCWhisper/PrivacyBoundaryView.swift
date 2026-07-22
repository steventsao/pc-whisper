import SwiftUI

struct PrivacyBoundaryView: View {
    let manifest: PrivacyManifest

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Data boundary", systemImage: "lock.shield.fill")
                    .font(.headline)
                Spacer()
                Label("Audio stays local", systemImage: "waveform")
                    .foregroundStyle(.green)
            }

            LabeledContent("Rewrite destination", value: manifest.destination)
            LabeledContent("Intermediary", value: manifest.intermediary)

            if manifest.sentFields.isEmpty == false {
                DisclosureGroup("Sent for this rewrite") {
                    PrivacyFieldListView(
                        fields: manifest.sentFields,
                        icon: "arrow.up.circle"
                    )
                }
            }

            DisclosureGroup("Never collected for rewriting") {
                PrivacyFieldListView(
                    fields: manifest.excludedFields,
                    icon: "checkmark.shield"
                )
            }
        }
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
    }
}
