import AmplitudeUnified

let amplitude = Amplitude(
    apiKey: Bundle.main.object(forInfoDictionaryKey: "AMPLITUDE_API_KEY") as? String ?? "",
    logger: ConsoleLogger(logLevel: LogLevelEnum.off.rawValue)
)

enum Analytics {
    /// source: 詳細をどこから開いたか(category / popular / search / map / related / bookmark / comment / notification)
    static func trackYokaiViewed(name: String, documentId: String, source: String) {
        amplitude.track(eventType:"yokai_viewed", eventProperties: [
            "yokai_name": name,
            "document_id": documentId,
            "source": source
        ])
    }

    static func trackStoryOpened(yokaiName: String) {
        amplitude.track(eventType: "story_opened", eventProperties: ["yokai_name": yokaiName])
    }

    static func trackMapSpotTapped(spotName: String, prefecture: String) {
        amplitude.track(eventType:"map_spot_tapped", eventProperties: [
            "spot_name": spotName,
            "prefecture": prefecture
        ])
    }

    static func trackEventLinkTapped(title: String, link: String) {
        amplitude.track(eventType:"event_link_tapped", eventProperties: [
            "event_title": title,
            "event_link": link
        ])
    }

    static func trackSearch(keyword: String) {
        amplitude.track(eventType:"search", eventProperties: [
            "keyword": keyword
        ])
    }

    // 検索ヒット0件（コンテンツの穴＝追加すべき妖怪の発見用）
    static func trackSearchNoResult(keyword: String) {
        amplitude.track(eventType:"search_no_result", eventProperties: [
            "keyword": keyword
        ])
    }

    // 通知許可プロンプトの結果（granted: 許可した/しなかった）。通知施策の母数把握用
    static func trackNotificationPermission(granted: Bool) {
        amplitude.track(eventType:"notification_permission", eventProperties: [
            "granted": granted
        ])
    }

    // 通知タップ（type: yokai / event / other）
    static func trackNotificationOpened(type: String) {
        amplitude.track(eventType:"notification_opened", eventProperties: [
            "type": type
        ])
    }

    // アプリ起動の流入元（source: url / notification）。通常起動はsession_startで足りるため計測しない
    static func trackAppOpened(source: String) {
        amplitude.track(eventType:"app_opened", eventProperties: [
            "source": source
        ])
    }

    // 画面表示（page view相当）
    static func trackScreenView(screenName: String) {
        amplitude.track(eventType: "screen_view", eventProperties: [
            "screen_name": screenName
        ])
    }

    // タブ切り替え
    static func trackTabChanged(tabName: String) {
        amplitude.track(eventType: "tab_changed", eventProperties: [
            "tab_name": tabName
        ])
    }

    // ブックマーク登録/解除
    static func trackFavoriteToggled(yokaiName: String, documentId: String, isFavorite: Bool) {
        amplitude.track(eventType: "favorite_toggled", eventProperties: [
            "yokai_name": yokaiName,
            "document_id": documentId,
            "is_favorite": isFavorite
        ])
    }

    // コメント投稿
    static func trackCommentPosted(documentId: String) {
        amplitude.track(eventType: "comment_posted", eventProperties: [
            "document_id": documentId
        ])
    }

    // カテゴリ選択
    static func trackCategorySelected(category: String) {
        amplitude.track(eventType: "category_selected", eventProperties: [
            "category": category
        ])
    }

    // シェア(共有シートを開いた時点。誤タップやキャンセルも含むので、実際の共有は share_completed を見る)
    static func trackAppShared() {
        amplitude.track(eventType: "app_shared")
    }

    // app_shared を完了の意味に変えないのは、過去のデータと比べられなくなるため
    static func trackShareCompleted(yokaiName: String, activityType: String?) {
        amplitude.track(eventType: "share_completed", eventProperties: [
            "yokai_name": yokaiName,
            "activity_type": activityType ?? "unknown"
        ])
    }

    // 「表示された」でなく「求めた」と名付けるのは、Appleが実際に出したかをアプリに教えないため
    static func trackReviewRequested() {
        amplitude.track(eventType: "review_requested")
    }

    // 書体の変更(Noto Sans など同梱フォントを足すかの判断材料)
    static func trackFontChanged(font: String) {
        amplitude.track(eventType: "font_changed", eventProperties: [
            "font": font
        ])
    }
}
