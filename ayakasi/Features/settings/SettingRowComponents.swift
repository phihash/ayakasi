import SwiftUI

struct SettingRowButton: View {
    let title: String
    var color: Color = .primary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .appFont(.subheadline)
                Spacer()
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .foregroundStyle(color)
    }
}

struct SettingRowLink<Destination: View>: View {
    let title: String
    let destination: Destination

    var body: some View {
        NavigationLink(destination: destination) {
            SettingLinkLabel(title: title)
        }
        .foregroundStyle(.primary)
    }
}

struct SettingLinkLabel: View {
    let title: String

    var body: some View {
        HStack {
            Text(title)
                .appFont(.subheadline)
            Spacer()
            Image(systemName: "chevron.right")
                .appFont(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

struct SettingRowToggle: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        HStack {
            Text(title)
                .appFont(.subheadline)
            Spacer()
            Toggle("", isOn: $isOn)
                .labelsHidden()
        }
        .padding(.vertical, 12)
        .foregroundStyle(.primary)
    }
}
