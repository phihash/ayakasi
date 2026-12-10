import SwiftUI
import os

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}

private enum HomeTab: String, CaseIterable {
    case events = "イベント"
    case news = "ニュース"
}

private enum EventFilter: String, CaseIterable {
    case all = "すべて"
    case ongoing = "開催中だけ"
    case endingSoon = "終了間近"
    case upcoming = "開催していない"
}

// ホームのイベント・ニュース切り替え。カードの一覧の上に置くので、下線よりカプセルの方がなじむ
private struct PillTabBar: View {
    @Binding var selection: HomeTab
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 4) {
            ForEach(HomeTab.allCases, id: \.self) { item in
                let isSelected = item == selection
                Button {
                    withAnimation(.snappy(duration: 0.25)) { selection = item }
                } label: {
                    Text(item.rawValue)
                        .appFont(.subheadline)
                        .fontWeight(.bold)
                        .foregroundStyle(isSelected ? Color.white : Color.appTextSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(Color.appSecondary)
                                    .matchedGeometryEffect(id: "pill", in: pill)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Capsule().fill(Color.appCardBackground))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

struct HomeView: View {
    @State private var tab: HomeTab = .events
    @State private var eventFilter: EventFilter = .all
    @State private var eventItems: [EventItem]?
    @State private var isLoadingEvents = true
    @State private var selectedEventUrl: URL?
    @State private var noticeItem: NoticeItem?
    @EnvironmentObject private var router: DeepLinkRouter
    
    
    private static let isoFormatter = ISO8601DateFormatter()

    // お知らせの期間チェック(お知らせJSONは本当のUTC時刻で書かれている)
    private func isWithinDateRange(startDateTime: String?, endDateTime: String?) -> Bool {
        let now = Date()
        let formatter = Self.isoFormatter
        
        // 開始時刻チェック
        if let startDateTimeString = startDateTime,
           let startDateTime = formatter.date(from: startDateTimeString),
           now < startDateTime {
            return false // まだ開始していない
        }
        
        // 終了時刻チェック
        if let endDateTimeString = endDateTime,
           let endDateTime = formatter.date(from: endDateTimeString),
           now > endDateTime {
            return false // すでに終了している
        }
        
        return true
    }
    
    private func filteredEvents(on date: Date) -> [EventItem] {
        let shown = (eventItems ?? []).filter { $0.isActive == true && ($0.daysUntilEnd(on: date) ?? 0) >= 0 }
        if eventFilter == .endingSoon {
            return shown.filter { $0.isEndingSoon(on: date) }
                .sorted { ($0.endDate ?? .distantFuture) < ($1.endDate ?? .distantFuture) }
        }
        let upcoming = shown.filter { !$0.hasStarted(on: date) }
        if eventFilter == .upcoming { return upcoming }
        let ongoing = shown.filter { $0.hasStarted(on: date) }
        let ordered = ongoing.filter { $0.image != nil } + ongoing.filter { $0.image == nil }
        return eventFilter == .ongoing ? ordered : ordered + upcoming
    }
    
    var activeNotice: NoticeItem? {
        guard let notice = noticeItem else { return nil }
        guard notice.isActive else { return nil }
        return isWithinDateRange(startDateTime: notice.startDateTime, endDateTime: notice.endDateTime) ? notice : nil
    }
    
    private func loadNoticeItem() async -> NoticeItem? {
        guard let url = URL(string: AppConstants.noticeDataURL) else { return nil }
        
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let notice = try JSONDecoder().decode(NoticeItem.self, from: data)
            return notice
        } catch{
            return nil
        }
    }
    
    private func loadEvents() async {
        async let eventsResult = loadEventsData()
        async let noticeResult = loadNoticeItem()
        
        let (events, notice) = await (eventsResult, noticeResult)
        
        await MainActor.run {
            self.eventItems = events
            self.isLoadingEvents = false
            self.noticeItem = notice
        }
    }
    
    private func loadEventsData() async -> [EventItem]? {
        guard let url = URL(string: AppConstants.events2DataURL) else { return nil }
        
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let events = try JSONDecoder().decode([EventItem].self, from: data)
            return events
        } catch {
            Logger.data.error("イベント読み込み失敗: \(String(describing: error))")
            return nil
        }
    }
    var body: some View {
        NavigationStack{
            VStack(spacing: 0) {
                PillTabBar(selection: $tab)

                // 中身は横スワイプでも切り替えられる(上のタブとselectionを共有)
                TabView(selection: $tab) {
                    ScrollView {
                        noticeView
                        Group {
                            if isLoadingEvents {
                                ProgressView("イベントを取得中です")
                            } else if eventItems == nil {
                                Text("イベントを読み込めませんでした")
                            } else {
                                TimelineView(.periodic(from: EventItem.calendar.startOfDay(for: .now), by: 24 * 60 * 60)) { context in
                                    EventsSection(filteredEvents: filteredEvents(on: context.date),
                                                  date: context.date, selectedEventUrl: $selectedEventUrl)
                                }
                            }
                        }
                        .padding(.top, 8)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .safeAreaInset(edge: .bottom, alignment: .trailing, spacing: 0) {
                        BottomFilterMenu(accessibilityName: "イベントの絞り込み",
                                         options: EventFilter.allCases, selection: $eventFilter,
                                         title: \.rawValue)
                    }
                    .tag(HomeTab.events)

                    ScrollView {
                        noticeView
                        NewsView()
                            .padding(.top, 8)
                    }
                    .contentMargins(.bottom, 32, for: .scrollContent)
                    .tag(HomeTab.news)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
            .background(Color.appBackground)
            
            .settingsNavigation(from: .events)
            .task {
                await loadEvents()
            }
            .sheet(item: $selectedEventUrl) { url in
                SafariView(url: url)
            }
            .onChange(of: router.pendingEventURL) { _, url in
                consumeEventDeepLink(url)
            }
            .onAppear {
                // イベントタブを見たタイミングで通知許可を求める（未決定のときだけ）
                PushAuthorization.requestIfNeeded()
                // コールド起動（通知タップで起動）時の取りこぼし対策
                consumeEventDeepLink(router.pendingEventURL)
            }
        }
    }

    @ViewBuilder
    private var noticeView: some View {
        if let notice = activeNotice {
            NoticeSection(notice: notice)
        }
    }

    /// 通知タップで来たイベントURLを消化して SafariView で開く
    private func consumeEventDeepLink(_ url: URL?) {
        guard let url else { return }
        tab = .events
        selectedEventUrl = url
        router.pendingEventURL = nil
    }
}
