import SwiftUI

struct BottomFilterMenu<Option: Hashable>: View {
    let accessibilityName: String
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String

    var body: some View {
        Menu {
            ForEach(options, id: \.self) { option in
                let name = title(option)
                Button(option == selection ? "\(name)（選択中）" : name) {
                    selection = option
                }
            }
        } label: {
            HStack(spacing: 8) {
                VStack(spacing: 3) {
                    ForEach([16, 11, 6], id: \.self) { width in
                        Capsule().frame(width: CGFloat(width), height: 2)
                    }
                }
                .accessibilityHidden(true)
                Text("絞り込み")
                Text(title(selection))
                    .foregroundStyle(Color.appSecondary)
            }
            .appFont(.subheadline, weight: .semibold)
            .foregroundStyle(Color.appTextPrimary)
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .background(Color.appCardBackground, in: Capsule())
            .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
        }
        .menuIndicator(.hidden)
        .menuOrder(.fixed)
        .accessibilityLabel(accessibilityName)
        .accessibilityValue(title(selection))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color.appBackground)
    }
}
