import SwiftUI

struct PrivacyFieldListView: View {
    let fields: [String]
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(fields, id: \.self) { field in
                Label(field, systemImage: icon)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 6)
    }
}
