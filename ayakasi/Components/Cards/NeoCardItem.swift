import SwiftUI
import Kingfisher

struct NeoCardItem: View {
    let item: Ayakasi
    let onTap: () -> Void
    @EnvironmentObject var favoriteService: FavoriteService
    @EnvironmentObject private var toast: AppToast

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // イメージエリア（タップで詳細遷移）
            Button(action: onTap) {
                GeometryReader { proxy in
                    ZStack {
                        if item.imageName == "NoImage" {
                            Color.gray.opacity(0.12)
                            VStack(spacing: 4) {
                                Image(systemName: "questionmark.square")
                                    .font(.system(size: 32))
                                Text("No Image")
                                    .appFont(.caption2)
                            }
                            .foregroundColor(.appTextSecondary)
                        } else {
                            KFImage(URL(string: item.imageName))
                                .placeholder {
                                    Image("loading")
                                        .resizable()
                                        .scaledToFill()
                                }
                                // 原画は1000px前後・平均1MBあり、一覧で原寸デコードするとメモリを食うので表示サイズに縮める(原画はディスクに残し詳細画面で使う)
                                // 200固定にしないのは、iPadの3列ではカードが200ptより大きく、ぼやけるため(0幅で縮めないよう下限を付ける)
                                .downsampling(size: CGSize(width: max(proxy.size.width, 100), height: max(proxy.size.width, 100)))
                                .scaleFactor(UIScreen.main.scale)
                                .cacheOriginalImage()
                                .resizable()
                                .scaledToFill()
                                .frame(width: proxy.size.width, height: proxy.size.width)
                                .clipped()
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .aspectRatio(1, contentMode: .fit)
                .clipped()
            }
            .buttonStyle(.plain)

            // 名前（長ければ…で省略）+ ブックマーク（固定幅）
            HStack(spacing: 0) {
                Button(action: onTap) {
                    Text(item.name)
                        .appFont(.subheadline)
                        .fontWeight(.bold)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .foregroundColor(.appTextPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: 52)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    let isAddingFavorite = !favoriteService.isFavoriteYokai(item.documentId)
                    favoriteService.toggleFavoriteYokai(item.documentId)
                    if isAddingFavorite {
                        toast.show("\(item.name)をブックマークに追加しました", position: .top)
                    } else {
                        toast.show("\(item.name)のブックマークを解除しました！", position: .top)
                    }
                    Analytics.trackFavoriteToggled(
                        yokaiName: item.name,
                        documentId: item.documentId,
                        isFavorite: isAddingFavorite
                    )
                } label: {
                    let isFav = favoriteService.isFavoriteYokai(item.documentId)
                    Image(systemName: isFav ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(isFav ? .appSecondary : .appTextSecondary)
                        .frame(width: 36, height: 52)
                        .contentShape(Rectangle())
                        .accessibilityLabel(isFav ? "ブックマーク済み" : "ブックマーク")
                }
                .buttonStyle(.plain)
            }
            .padding(.leading, 10)
            .padding(.trailing, 4)
        }
        .background(Color.appCardBackground)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.08), radius: 4, x: 0, y: 2)
        .padding(.horizontal, 2)
    }
}

extension NeoCardItem {
    // adaptiveにしないのは、iPad横向きで4〜5列になりカードが小さくなりすぎるため。Split Viewで狭いとcompactになり2列に戻る
    static func gridColumns(_ sizeClass: UserInterfaceSizeClass?) -> [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 12), count: sizeClass == .regular ? 3 : 2)
    }
}
