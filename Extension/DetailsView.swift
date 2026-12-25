import SwiftUI

struct DetailsView: View {
    let info: MediaInfo

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(info.sections, id: \.self) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        Label(section.title, systemImage: section.symbol)
                            .font(.headline)
                        ForEach(section.rows, id: \.self) { row in
                            HStack(alignment: .firstTextBaseline) {
                                Text(row.label).foregroundStyle(.secondary)
                                Spacer(minLength: 12)
                                Text(row.value)
                                    .multilineTextAlignment(.trailing)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .textSelection(.enabled)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            .font(.callout)
            .monospacedDigit()
            .padding(16)
        }
    }
}
