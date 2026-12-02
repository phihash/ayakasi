import SwiftUI

enum CatalogRoute: Hashable {
    case settings
    case comments
    case detail(Ayakasi, source: String)
}

struct SearchView: View {
    @Binding var path: NavigationPath
    @State private var searchText = ""
    @State private var lastTrackedKeyword = ""
    @State private var selectedCategory = YokaiCategories.popularLabel
    @Environment(\.horizontalSizeClass) private var sizeClass
    private var columns: [GridItem] { NeoCardItem.gridColumns(sizeClass) }

    // よく見られている(デフォ・軽い) → すべて → 妖怪が1体以上いるカテゴリ
    private var availableCategories: [String] {
        [YokaiCategories.popularLabel, "すべて"] + YokaiCategories.searchCategories
    }

    private var filteredYokai: [Ayakasi] {
        if selectedCategory == YokaiCategories.popularLabel {
            return YokaiCategories.popularYokai
        } else if selectedCategory == "すべて" {
            return ayakasis
        } else {
            return ayakasis.filter { $0.categories.contains(selectedCategory) }
        }
    }

    private var trimmedSearchText: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func searchResults(for keyword: String) -> [Ayakasi] {
        ayakasis.filter { ayakasi in
            ayakasi.name.localizedCaseInsensitiveContains(keyword) ||
            ayakasi.categories.contains(where: { $0.localizedCaseInsensitiveContains(keyword) }) ||
            (ayakasi.relatedSpots?.contains(where: { $0.prefecture.localizedCaseInsensitiveContains(keyword) }) ?? false) ||
            (ayakasi.searchKeywords?.contains(where: { $0.localizedCaseInsensitiveContains(keyword) }) ?? false)
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                if trimmedSearchText.isEmpty {
                    catalog
                } else {
                    results
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.appBackground)
            .navigationTitle("図鑑")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "妖怪名・地域で検索")
            .onSubmit(of: .search) { trackSearchIfNeeded(trimmedSearchText) }
            .onDisappear { trackSearchIfNeeded(trimmedSearchText) }
            .onChange(of: trimmedSearchText) { previous, current in
                if current.isEmpty {
                    trackSearchIfNeeded(previous)
                    lastTrackedKeyword = ""
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: CatalogRoute.settings) {
                        Label("設定", systemImage: "gearshape")
                    }
                }
            }
            .navigationDestination(for: CatalogRoute.self) { route in
                switch route {
                case .settings:
                    SettingView()
                        .onAppear { Analytics.trackScreenView(screenName: "設定") }
                case .comments:
                    CommunityView()
                        .onAppear { Analytics.trackScreenView(screenName: "コメント") }
                case .detail(let yokai, let source):
                    NeoDetail(yokai: yokai, source: source)
                }
            }
        }
        .onChange(of: selectedCategory) { _, category in
            Analytics.trackCategorySelected(category: category)
        }
    }

    private var catalog: some View {
        VStack(spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    categoryMenu
                    Spacer()
                    commentsLink
                }
                VStack(alignment: .leading) {
                    categoryMenu
                    commentsLink
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(filteredYokai, id: \.id) { yokai in
                    NeoCardItem(item: yokai) {
                        let source = selectedCategory == YokaiCategories.popularLabel ? "popular" : "category"
                        path.append(CatalogRoute.detail(yokai, source: source))
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
    }

    private var categoryMenu: some View {
        Menu {
            Picker("カテゴリ", selection: $selectedCategory) {
                ForEach(availableCategories, id: \.self) { Text($0).tag($0) }
            }
        } label: {
            HStack(spacing: 4) {
                Text(selectedCategory).appFont(.subheadline, weight: .semibold)
                Image(systemName: "chevron.down").appFont(.caption2)
            }
            .foregroundStyle(Color.appTextPrimary)
            .frame(minHeight: 44)
        }
        .accessibilityLabel("カテゴリ")
        .accessibilityValue(selectedCategory)
    }

    private var commentsLink: some View {
        NavigationLink(value: CatalogRoute.comments) {
            Label("最近のコメント", systemImage: "bubble.left.and.bubble.right")
                .appFont(.subheadline)
                .frame(minHeight: 44)
        }
    }

    @ViewBuilder
    private var results: some View {
        let matches = searchResults(for: trimmedSearchText)
        if matches.isEmpty {
            VStack(spacing: 12) {
                FlusteredKozou().accessibilityHidden(true)
                Text("「\(searchText)」はヒットしませんでした")
                    .appFont(.subheadline)
                    .foregroundStyle(Color.appTextSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 32)
        } else {
            LazyVStack(spacing: 10) {
                ForEach(matches, id: \.id) { yokai in
                    YokaiSearchResultItem(yokai: yokai) {
                        trackSearchIfNeeded(trimmedSearchText)
                        path.append(CatalogRoute.detail(yokai, source: "search"))
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }

    private func trackSearchIfNeeded(_ keyword: String) {
        guard !keyword.isEmpty, keyword != lastTrackedKeyword else { return }
        lastTrackedKeyword = keyword
        Analytics.trackSearch(keyword: keyword)
        if searchResults(for: keyword).isEmpty {
            Analytics.trackSearchNoResult(keyword: keyword)
        }
    }
}

private struct FlusteredKozou: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Image("search-kozou")
            .resizable()
            .scaledToFit()
            .frame(width: 128, height: 128)
            .overlay(alignment: .topLeading) {
                if reduceMotion {
                    Self.drop(size: 12, tilt: -110)
                        .offset(x: 114, y: 22)
                } else {
                    Color.clear
                        .keyframeAnimator(initialValue: 0.0, repeating: true) { layer, time in
                            layer.overlay(alignment: .topLeading) {
                                Self.movingDrop(size: 13, tilt: -112, rise: -9, progress: time)
                                    .offset(x: 101, y: 28)
                                Self.movingDrop(size: 9, tilt: -84, rise: 2, progress: time - 0.18)
                                    .offset(x: 105, y: 36)
                            }
                        } keyframes: { _ in
                            MoveKeyframe(0)
                            LinearKeyframe(1.18, duration: 0.46)
                            LinearKeyframe(1.18, duration: 1.7)
                        }
                }
            }
    }

    private nonisolated static func drop(size: CGFloat, tilt: Double) -> some View {
        Image(systemName: "drop.fill")
            .resizable()
            .scaledToFit()
            .foregroundStyle(Color(red: 0.34, green: 0.64, blue: 0.72))
            .frame(width: size * 0.7, height: size)
            .rotationEffect(.degrees(tilt))
    }

    private nonisolated static func movingDrop(size: CGFloat, tilt: Double, rise: CGFloat, progress: Double) -> some View {
        let t = min(max(progress, 0), 1)
        let travel = 1 - (1 - t) * (1 - t)
        return drop(size: size, tilt: tilt)
            .scaleEffect(x: 0.7 + 0.55 * travel, y: 0.85)
            .offset(x: 24 * travel, y: rise * travel)
            .opacity(min(t / 0.12, 1, (1 - t) / 0.38))
    }
}
