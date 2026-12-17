import SwiftUI
import RiveRuntime

struct SearchView: View {
    @State private var path = NavigationPath()
    @State private var searchText = ""
    @State private var lastTrackedKeyword = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var trimmedSearchText: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // localizedCaseInsensitiveContains はひらがなとカタカナを区別するため、「イッタンモメン」が「いったんもめん」に当たらない
    private func foldKana(_ text: String) -> String {
        text.applyingTransform(.hiraganaToKatakana, reverse: false) ?? text
    }

    private func searchResults(for keyword: String) -> [Ayakasi] {
        let keyword = foldKana(keyword)
        let hit: (String) -> Bool = { foldKana($0).localizedCaseInsensitiveContains(keyword) }
        return ayakasis.filter { ayakasi in
            hit(ayakasi.name) ||
            ayakasi.categories.contains(where: hit) ||
            (ayakasi.relatedSpots?.contains(where: { hit($0.prefecture) }) ?? false) ||
            (ayakasi.searchKeywords?.contains(where: hit) ?? false)
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                if trimmedSearchText.isEmpty {
                    VStack(spacing: 12) {
                        AsyncRiveUIViewRepresentable {
                            let worker = try await Worker()
                            let file = try await RiveRuntime.File(source: .local("search-kozou", .main), worker: worker)
                            return try await Rive(file: file)
                        }
                            .paused(reduceMotion)
                            .frame(width: 144, height: 116)
                            .accessibilityHidden(true)
                            .allowsHitTesting(false)
                        Text("妖怪の名前や、ゆかりの地の都道府県で探せます")
                            .appFont(.subheadline)
                            .foregroundStyle(Color.appTextSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 32)
                    .padding(.horizontal, 24)
                } else {
                    results
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.appBackground)
            .settingsNavigation(from: .search)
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
            .navigationDestination(for: CatalogRoute.self) { route in
                if case .detail(let yokai, let source) = route {
                    NeoDetail(yokai: yokai, source: source)
                }
            }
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
