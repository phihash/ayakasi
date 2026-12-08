import SwiftUI

struct RegisterView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var toast: AppToast
    @EnvironmentObject var authVM: AuthViewModel
    @FocusState private var focus: Field?
    @State private var selectedDocument: LegalDocument?
    @State private var fieldsWidth: CGFloat = 0

    private enum Field { case email, password, confirm }

    var body: some View {
        ScrollView {
            Group {
                if authVM.authStatus == .waitingVerification {
                    verificationSent
                } else {
                    form
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if authVM.authStatus == .none {
                AuthSubmitBar(title: "登録", isLoading: authVM.isProcessing, action: submit)
            }
        }
        .background(Color.appBackground.ignoresSafeArea())
        .navigationDestination(item: $selectedDocument) { document in
            LegalDocumentView(document: document)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active && authVM.authStatus == .waitingVerification {
                Task { await checkVerification() }
            }
        }
        .onChange(of: authVM.authStatus) { previous, current in
            if previous == .waitingVerification && current == .authenticated {
                dismiss()
                toast.show("登録が完了しました")
            }
        }
        .navigationTitle("新規登録")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var form: some View {
        VStack(spacing: 16) {
            VStack(spacing: 16) {
                AuthField(title: "メールアドレス", focused: focus == .email) {
                    TextField("mail@example.com", text: $authVM.email)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.emailAddress)
                        .focused($focus, equals: .email)
                        .submitLabel(.next)
                        .onSubmit { focus = .password }
                }
                .padding(.trailing, fieldsWidth * 0.1)

                AuthField(title: "パスワード", focused: focus == .password, clearableText: $authVM.password) {
                    SecureField("6文字以上", text: $authVM.password)
                        .textContentType(.newPassword)
                        .focused($focus, equals: .password)
                        .submitLabel(.next)
                        .onSubmit { focus = .confirm }
                }

                AuthField(title: "パスワード（確認）", focused: focus == .confirm, clearableText: $authVM.confirmPassword) {
                    SecureField("もう一度入力", text: $authVM.confirmPassword)
                        .textContentType(.newPassword)
                        .focused($focus, equals: .confirm)
                        .submitLabel(.go)
                        .onSubmit(submit)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { fieldsWidth = $0 }

            terms
        }
        .padding(.top, 12)
    }

    private func submit() {
        focus = nil
        Task {
            if let error = await authVM.signUp() {
                toast.show(error, position: .top, style: .error)
            }
        }
    }

    private func checkVerification(userInitiated: Bool = false) async {
        guard authVM.authStatus == .waitingVerification, !authVM.isProcessing else { return }
        if let error = await authVM.checkEmailVerification() {
            toast.show(error, position: .top, style: .error)
        } else if userInitiated && authVM.authStatus == .waitingVerification {
            toast.show("メールアドレスの認証が完了していません", position: .top, style: .error)
        }
    }

    private var terms: some View {
        Text("登録すると、[利用規約](#terms)および[プライバシーポリシー](#privacy)に同意したものとみなされます。")
            .appFont(.footnote)
            .foregroundStyle(Color.appTextSecondary)
            .tint(Color.appSecondary)
            .multilineTextAlignment(.center)
            .environment(\.openURL, OpenURLAction { url in
                switch url.fragment {
                case "terms": selectedDocument = .terms
                case "privacy": selectedDocument = .privacy
                default: return .discarded
                }
                focus = nil
                return .handled
            })
            .padding(.top, 4)
    }

    private var verificationSent: some View {
        VStack(spacing: 24) {
            VStack(spacing: 16) {
                Image(systemName: "envelope.badge.shield.half.filled")
                    .font(.system(size: 52))
                    .foregroundStyle(Color.appSecondary)
                    .padding(.bottom, 4)

                Text("認証メールを送信しました")
                    .appFont(.title3, weight: .bold)
                    .foregroundStyle(Color.appTextPrimary)

                Text("届いたメールのリンクを開いて認証を完了してください。見当たらないときは迷惑メールフォルダもご確認ください。")
                    .appFont(.subheadline)
                    .foregroundStyle(Color.appTextSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 48)

            AuthPrimaryButton(title: "メールを確認した", isLoading: authVM.isProcessing) {
                Task { await checkVerification(userInitiated: true) }
            }
            .padding(.top, 8)

            Button("認証メールを再送信") {
                Task {
                    if let error = await authVM.resendVerificationEmail() {
                        toast.show(error, position: .top, style: .error)
                    }
                }
            }
            .appFont(.subheadline, weight: .medium)
            .foregroundStyle(Color.appSecondary)
            .disabled(authVM.isProcessing)
        }
    }
}
