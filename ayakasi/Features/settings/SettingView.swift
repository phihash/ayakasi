import SwiftUI
import Kingfisher
import UIKit

enum SettingsOrigin: String {
    case catalog = "図鑑"
    case search = "検索"
    case events = "イベント・ニュース"
    case bookmarks = "ブックマーク"
}

extension View {
    func settingsNavigation(from origin: SettingsOrigin) -> some View {
        self
            .navigationTitle(origin.rawValue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: origin) {
                        Label("設定", systemImage: "gearshape")
                    }
                }
            }
            .navigationDestination(for: SettingsOrigin.self) { source in
                SettingView(origin: source)
                    .onAppear { Analytics.trackScreenView(screenName: "設定") }
            }
    }
}

// 画面名を表示するため標準の戻るボタンを隠しても、この画面では左端スワイプを使えるようにする。
private struct SettingsSwipeBack: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        private weak var popGesture: UIGestureRecognizer?
        private weak var previousDelegate: UIGestureRecognizerDelegate?
        private var wasEnabled = false

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard popGesture == nil, let navigationController, navigationController.viewControllers.count > 1,
                  let gesture = navigationController.interactivePopGestureRecognizer else { return }
            popGesture = gesture
            previousDelegate = gesture.delegate
            wasEnabled = gesture.isEnabled
            gesture.delegate = nil
            gesture.isEnabled = true
        }

        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            guard let gesture = popGesture else { return }
            gesture.delegate = previousDelegate
            gesture.isEnabled = wasEnabled
            popGesture = nil
        }
    }
}

struct SettingView: View {
    let origin: SettingsOrigin
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var toast: AppToast
    @EnvironmentObject var authVM : AuthViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var iconPlayCount = 0
    @State private var showRegistration = false
    @State private var showLogin = false
    @State private var showLogoutAlert = false
    @State private var showDeleteAccountAlert = false
    @State private var showClearCacheAlert = false
    @State private var showDeleteError = false
    @State private var deletePassword = ""
    @State private var currentAppIconName = UIApplication.shared.alternateIconName
    @AppStorage("isDarkMode") private var isDarkMode = false
    @AppStorage(AppFontChoice.storageKey) private var fontChoice: AppFontChoice = .standard
    @State private var messages: [Message] = []

    private var headerIconType: AppIcon {
        currentAppIconName.flatMap(AppIcon.init(rawValue:)) ?? .primary
    }

    @ViewBuilder
    private var headerIcon: some View {
        let icon = headerIconType
        let still = Image(icon.imageName).resizable().scaledToFill()
        if reduceMotion || scenePhase != .active {
            still
        } else if icon == .primary {
            if let url = Bundle.main.url(forResource: "kozou-blink", withExtension: "gif") {
                KFAnimatedImage.dataProvider(LocalFileImageDataProvider(fileURL: url))
                    .cacheMemoryOnly()
                    .configure { $0.contentMode = .scaleAspectFill }
                    .placeholder { still }
            } else {
                still
            }
        } else {
            AppIconReaction(icon: icon, playCount: iconPlayCount)
                .task {
                    try? await Task.sleep(for: .milliseconds(400))
                    while !Task.isCancelled {
                        iconPlayCount += 1
                        try? await Task.sleep(for: .seconds(3.5))
                    }
                }
                .id(icon)
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 12) {
                    headerIcon
                        .frame(width: 80, height: 80)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    Text("妖怪図鑑")
                        .appFont(.title3)
                        .fontWeight(.semibold)

                    Text("Version \(Bundle.main.appVersion)")
                        .appFont(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 20)


                VStack(spacing: 6) {
                    SettingRowLink(title: "匿名で問い合わせ", destination: WebView(url: URL(string: AppConstants.contactFormURL)))
                        .simultaneousGesture(TapGesture().onEnded {
                            Analytics.trackScreenView(screenName: "匿名で問い合わせ")
                        })

                    NavigationLink {
                        MessageUI(messages: messages)
                            .onAppear { Analytics.trackScreenView(screenName: "みなさんの声") }
                    } label: {
                        HStack {
                            Text("みなさんの声")
                                .appFont(.subheadline)
                            if Message.hasNew(in: messages) {
                                Text("NEW")
                                    .appFont(.caption2)
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.red)
                                    .cornerRadius(4)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .appFont(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .foregroundStyle(.primary)

                    SettingRowLink(title: "プライバシーポリシー", destination: LegalDocumentView(document: .privacy))

                    SettingRowLink(title: "利用規約", destination: LegalDocumentView(document: .terms))
                    Divider()
                        .padding(.leading, 4)
                        .padding(.vertical, 12)

                    if authVM.authStatus != .authenticated {
                        Button {
                            showRegistration = true
                        } label: {
                            SettingLinkLabel(title: "新規登録")
                        }
                        .foregroundStyle(.primary)

                        Button {
                            showLogin = true
                        } label: {
                            SettingLinkLabel(title: "ログイン")
                        }
                        .foregroundStyle(.primary)
                    }

                    if authVM.authStatus == .authenticated {
                        SettingRowLink(title: "パスワード変更", destination: ChangePasswordView())

                        SettingRowButton(title: "ログアウト") {
                            showLogoutAlert = true
                        }

                        SettingRowButton(title: "アカウント削除", color: .appError) {
                            showDeleteAccountAlert = true
                        }

                    }


                    Divider()
                        .padding(.leading, 4)
                        .padding(.vertical, 12)

                    SettingRowToggle(title: "ダークモード", isOn: $isDarkMode)

                    HStack {
                        Text("書体")
                            .appFont(.subheadline)
                        Spacer()
                        Picker("書体", selection: $fontChoice) {
                            ForEach(AppFontChoice.allCases) { Text($0.label).tag($0) }
                        }
                        .labelsHidden()
                        .onChange(of: fontChoice) { _, choice in
                            Analytics.trackFontChanged(font: choice.rawValue)
                        }
                    }
                    .padding(.vertical, 12)

                    SettingRowLink(title: "アプリアイコン", destination: IconSelect())

                    ShareLink(item: URL(string: "https://apps.apple.com/jp/app/%E5%A6%96%E6%80%AA%E5%9B%B3%E9%91%91/id6749905503")!) {
                        HStack {
                            Text("アプリを共有する")
                                .appFont(.subheadline)
                            Spacer()
                        }
                        .padding(.vertical, 12)
                    }
                    .foregroundStyle(.primary)

                    #if DEBUG
                    SettingRowLink(title: "画像の計測(DEBUG)", destination: ImageBenchmarkView())
                    #endif


                    SettingRowButton(title: "キャッシュを削除する") {
                        showClearCacheAlert = true
                    }


                }
                .padding(.horizontal, 20)
            }
            .padding(.bottom, 20)
        }
        .navigationTitle("設定")
        .navigationBarBackButtonHidden()
        .background { SettingsSwipeBack() }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.backward")
                            .accessibilityHidden(true)
                        Text(origin.rawValue)
                    }
                    .appFont(.subheadline, weight: .medium)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityHint("\(origin.rawValue)に戻ります")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            currentAppIconName = UIApplication.shared.alternateIconName
        }
        .task { messages = await Message.fetchAll() }
        .onReceive(NotificationCenter.default.publisher(for: .appIconDidChange)) { _ in
            currentAppIconName = UIApplication.shared.alternateIconName
        }
        .sheet(isPresented: $showLogin) { LoginView() }
        .sheet(isPresented: $showRegistration, onDismiss: {
            authVM.clearFields()
        }) {
            NavigationStack {
                RegisterView()
            }
            .presentationDetents([.height(480), .large])
            .presentationDragIndicator(.visible)
        }
        .alert("ログアウトしますか？", isPresented: $showLogoutAlert) {
            Button("キャンセル", role: .cancel) {}
            Button("ログアウト", role: .destructive) {
                if authVM.signOut() {
                    toast.show("ログアウトしました")
                } else {
                    toast.show("ログアウトできませんでした", style: .error)
                }
            }
        } message: {
            Text("ログアウトすると、再度ログインが必要になります。")
        }
        .alert("アカウントを削除しますか？", isPresented: $showDeleteAccountAlert) {
            SecureField("パスワード", text: $deletePassword)
            Button("キャンセル", role: .cancel) { deletePassword = "" }
            Button("アカウントを削除", role: .destructive) {
                Task {
                    let deleted = await authVM.deleteAccount(password: deletePassword)
                    deletePassword = ""
                    if deleted {
                        toast.show("アカウントを削除しました")
                    } else if authVM.deleteErrorMessage != nil {
                        showDeleteError = true
                    }
                }
            }
        } message: {
            Text("この操作は取り消せません。確認のためパスワードを入力してください。")
        }
        .alert("削除できませんでした", isPresented: $showDeleteError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(authVM.deleteErrorMessage ?? "")
        }
        .alert("キャッシュを削除しますか？", isPresented: $showClearCacheAlert) {
            Button("キャンセル", role: .cancel) {}
            Button("キャッシュを削除", role: .destructive) {
                KingfisherManager.shared.cache.clearMemoryCache()
                KingfisherManager.shared.cache.clearDiskCache()
            }
        } message: {
            Text("画像キャッシュが削除されます。")
        }
    }
}

struct ChangePasswordView: View {
    @EnvironmentObject private var authVM: AuthViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var current = ""
    @State private var newPassword = ""
    @State private var confirm = ""
    @State private var errorText = ""
    @State private var done = false
    @FocusState private var focus: Field?

    private enum Field { case current, new, confirm }

    var body: some View {
        ScrollView {
            if done {
                success
            } else {
                form
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.appBackground.ignoresSafeArea())
        .animation(.easeOut(duration: 0.2), value: errorText)
        .animation(.easeOut(duration: 0.25), value: done)
        .navigationTitle("パスワード変更")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var form: some View {
        VStack(spacing: 20) {
            Text("安全のため、現在のパスワードを確認してから変更します。")
                .appFont(.subheadline)
                .foregroundStyle(Color.appTextSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)

            VStack(spacing: 16) {
                AuthField(icon: "lock", title: "現在のパスワード", focused: focus == .current, clearableText: $current) {
                    SecureField("現在のパスワード", text: $current)
                        .textContentType(.password)
                        .focused($focus, equals: .current)
                        .submitLabel(.next)
                        .onSubmit { focus = .new }
                }
                AuthField(icon: "lock.rotation", title: "新しいパスワード", focused: focus == .new, clearableText: $newPassword) {
                    SecureField("6文字以上", text: $newPassword)
                        .textContentType(.newPassword)
                        .focused($focus, equals: .new)
                        .submitLabel(.next)
                        .onSubmit { focus = .confirm }
                }
                AuthField(icon: "lock.rotation", title: "新しいパスワード（確認）", focused: focus == .confirm, clearableText: $confirm) {
                    SecureField("もう一度入力", text: $confirm)
                        .textContentType(.newPassword)
                        .focused($focus, equals: .confirm)
                        .submitLabel(.go)
                        .onSubmit { submit() }
                }
            }

            AuthMessage(text: errorText)

            AuthPrimaryButton(title: "変更する", isLoading: authVM.isProcessing, action: submit)
                .padding(.top, 4)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 40)
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity)
    }

    private var success: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 52))
                .foregroundStyle(Color.appSuccess)
            Text("パスワードを変更しました")
                .appFont(.title3, weight: .bold)
                .foregroundStyle(Color.appTextPrimary)
            Button("閉じる") { dismiss() }
                .appFont(.subheadline, weight: .medium)
                .foregroundStyle(Color.appSecondary)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 64)
    }

    private func submit() {
        focus = nil
        Task {
            let err = await authVM.changePassword(current: current, new: newPassword, confirm: confirm)
            if let err {
                errorText = err
            } else {
                errorText = ""
                done = true
            }
        }
    }
}
