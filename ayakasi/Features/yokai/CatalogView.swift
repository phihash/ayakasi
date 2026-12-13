import SwiftUI

enum CatalogRoute: Hashable {
    case comments
    case detail(Ayakasi, source: String)
}

struct CatalogView: View {
    @Binding var path: NavigationPath
    @State private var selectedCategory = "すべて"
    @Environment(\.horizontalSizeClass) private var sizeClass
    private var columns: [GridItem] { NeoCardItem.gridColumns(sizeClass) }

    private var availableCategories: [String] {
        ["すべて"] + YokaiCategories.searchCategories
    }

    private var filteredYokai: [Ayakasi] {
        if selectedCategory == "すべて" {
            return ayakasis
        }
        return ayakasis.filter { $0.categories.contains(selectedCategory) }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 12) {
                    commentsLink
                        .frame(maxWidth: .infinity, alignment: .trailing)

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(filteredYokai, id: \.id) { yokai in
                            NeoCardItem(item: yokai) {
                                path.append(CatalogRoute.detail(yokai, source: "category"))
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
            .safeAreaInset(edge: .bottom, alignment: .trailing, spacing: 0) {
                BottomFilterMenu(accessibilityName: "図鑑の絞り込み",
                                 options: availableCategories, selection: $selectedCategory,
                                 title: { $0 })
            }
            .background(Color.appBackground)
            .settingsNavigation(from: .catalog)
            .navigationDestination(for: CatalogRoute.self) { route in
                switch route {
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

    private var commentsLink: some View {
        NavigationLink(value: CatalogRoute.comments) {
            Text("最近のコメント")
                .appFont(.subheadline)
                .frame(minHeight: 44)
        }
    }
}
