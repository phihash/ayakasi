import SwiftUI

struct Container: View {
    private enum Tab: String {
        case catalog = "図鑑"
        case spots = "スポット"
        case events = "イベント"
        case bookmarks = "ブックマーク"
    }

    @State private var selection: Tab = .catalog
    @State private var catalogPath = NavigationPath()
    @EnvironmentObject private var router: DeepLinkRouter
    @Environment(\.openURL) private var openURL
    @State private var updateURL: URL?
    @AppStorage("lastUpdatePromptAt") private var lastUpdatePromptAt = 0.0
    @StateObject private var store = YokaiStore.shared

    var body: some View {
        Group {
            switch store.phase {
            case .loading:
                ProgressView("読み込み中…")
            case .failed:
                ContentUnavailableView {
                    Label("読み込みに失敗しました", systemImage: "wifi.exclamationmark")
                } description: {
                    Text("通信環境を確認して、もう一度お試しください。")
                } actions: {
                    Button("もう一度読み込む") {
                        Task { await store.refresh() }
                    }
                    .buttonStyle(.borderedProminent)
                }
            case .ready:
                mainTab
            }
        }
        .onOpenURL { url in
            guard url.scheme == "ayakasi", url.host == "yokai",
                  let id = url.pathComponents.dropFirst().first else { return }
            Analytics.trackAppOpened(source: "url")
            router.pendingYokaiId = id
        }
    }

    private var mainTab: some View {
        ZStack{
            TabView(selection: $selection) {

                SearchView(path: $catalogPath)
                    .tabItem {
                        Image("search").renderingMode(.template)
                        Text(Tab.catalog.rawValue)
                    }
                    .tag(Tab.catalog)

                JapanView()
                    .tabItem {
                        Image("footprint").renderingMode(.template)
                        Text(Tab.spots.rawValue)
                    }
                    .tag(Tab.spots)

                HomeView()
                    .tabItem {
                        Image("event1").renderingMode(.template)
                        Text(Tab.events.rawValue)
                    }
                    .tag(Tab.events)

                NavigationStack {
                    FavoriteYokaiView {
                        catalogPath = NavigationPath()
                        selection = .catalog
                    }
                }
                .tabItem {
                    Image("tabBookmark").renderingMode(.template)
                    Text(Tab.bookmarks.rawValue)
                }
                .tag(Tab.bookmarks)
            }
            .tint(.appSecondary)
            .onChange(of: router.pendingYokaiId, initial: true) { _, id in
                guard let id else { return }
                router.pendingYokaiId = nil
                guard let yokai = yokaiById(id) else { return }
                catalogPath = NavigationPath([CatalogRoute.detail(yokai, source: "notification")])
                selection = .catalog
            }
            .onChange(of: router.pendingEventURL, initial: true) { _, url in
                if url != nil { selection = .events }
            }
            .onChange(of: selection) { _, tab in
                Analytics.trackTabChanged(tabName: tab.rawValue)
                Analytics.trackScreenView(screenName: tab.rawValue)
            }
            .task {
                // アップデート確認は1日1回まで（更新がある時だけ案内を出す）
                let now = Date().timeIntervalSince1970
                guard now - lastUpdatePromptAt > 86_400 else { return }
                if let url = await UpdateChecker.appStoreURLIfOutdated() {
                    updateURL = url
                    lastUpdatePromptAt = now
                }
            }
            .alert("アップデートがあります", isPresented: Binding(
                get: { updateURL != nil },
                set: { if !$0 { updateURL = nil } }
            )) {
                Button("更新する") {
                    if let updateURL { openURL(updateURL) }
                }
                Button("あとで", role: .cancel) { updateURL = nil }
            } message: {
                Text("最新バージョンがApp Storeで公開されています。")
            }
        }
    }
}

enum UpdateChecker {
    /// iTunes Lookup APIで最新版を取得し、現在のアプリより新しければApp StoreのURLを返す。
    /// ponytail: 任意アップデートの案内のみ。強制アップデートが要るならRemote Config等で最低バージョンを配信して判定に差し替え
    static func appStoreURLIfOutdated() async -> URL? {
        guard let bundleId = Bundle.main.bundleIdentifier,
              let current = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
              let lookupURL = URL(string: "https://itunes.apple.com/lookup?bundleId=\(bundleId)&country=jp") else {
            return nil
        }
        guard let (data, _) = try? await URLSession.shared.data(from: lookupURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = json["results"] as? [[String: Any]],
              let first = results.first,
              let latest = first["version"] as? String,
              let storeURLString = first["trackViewUrl"] as? String,
              let storeURL = URL(string: storeURLString) else {
            return nil
        }
        // "3.21.0" > "3.9.0" を正しく判定するため数値比較
        guard current.compare(latest, options: .numeric) == .orderedAscending else { return nil }
        return storeURL
    }
}
