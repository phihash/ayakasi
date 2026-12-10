import SwiftUI

struct EventsSection: View {
    let filteredEvents: [EventItem]
    let date: Date
    @Binding var selectedEventUrl: URL?

    var body: some View {
        if filteredEvents.isEmpty {
            Text("該当するイベントはありません")
                .appFont(.subheadline)
                .foregroundStyle(Color.appTextSecondary)
                .frame(maxWidth: .infinity, minHeight: 160)
        } else {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(filteredEvents.indices, id: \.self) { index in
                    EventListItem(event: filteredEvents[index], date: date) {
                        if let urlString = filteredEvents[index].link,
                           let url = URL(string: urlString) {
                            Analytics.trackEventLinkTapped(
                                title: filteredEvents[index].title ?? "イベント",
                                link: urlString
                            )
                            selectedEventUrl = url
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
    }
}
