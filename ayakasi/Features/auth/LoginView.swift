import SwiftUI

struct LoginView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var authVM: AuthViewModel
    @State private var fieldsWidth: CGFloat = 0
    @State private var showResetConfirm = false
    @FocusState private var focus: Field?

    private enum Field { case email, password }

    var body: some View {
        NavigationStack {
            form
                .navigationTitle("ログイン")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("閉じる") { dismiss() }
                    }
                }
        }
        .presentationDetents([.height(360), .large])
        .presentationDragIndicator(.visible)
        .onDisappear {
            authVM.clearFields()
            authVM.message = ""
        }
    }

    private var form: some View {
        ScrollView {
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

                    AuthField(title: "パスワード", focused: focus == .password) {
                        SecureField("6文字以上", text: $authVM.password)
                            .textContentType(.password)
                            .focused($focus, equals: .password)
                            .submitLabel(.go)
                            .onSubmit { submit() }
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { fieldsWidth = $0 }

                Button("パスワードをお忘れですか？") {
                    if authVM.email.isEmpty {
                        authVM.message = "再設定にはメールアドレスの入力が必要です"
                        focus = .email
                    } else {
                        showResetConfirm = true
                    }
                }
                .appFont(.subheadline, weight: .medium)
                .foregroundStyle(Color.appSecondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .disabled(authVM.isProcessing)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            AuthSubmitBar(title: "ログイン", message: authVM.message, isLoading: authVM.isProcessing, action: submit)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .animation(.easeOut(duration: 0.2), value: authVM.message)
        .alert("パスワード再設定", isPresented: $showResetConfirm) {
            Button("送信") { Task { await authVM.forgotPassword() } }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("\(authVM.email) に再設定メールを送信します")
        }
    }

    private func submit() {
        focus = nil
        Task {
            await authVM.signIn()
            if authVM.authStatus == .authenticated {
                dismiss()
            }
        }
    }
}

// MARK: - 認証画面の共有パーツ（LoginView / RegisterView で共用）

struct AuthSubmitBar: View {
    let title: String
    let message: String
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            AuthMessage(text: message)
                .labelStyle(.titleOnly)
            AuthPrimaryButton(title: title, isLoading: isLoading, action: action)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 8)
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity)
        .background(Color.appBackground)
    }
}

struct AuthField<Content: View>: View {
    var icon: String? = nil
    let title: String
    let focused: Bool
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .appFont(.footnote, weight: .semibold)
                .foregroundStyle(Color.appTextPrimary)

            HStack(spacing: 12) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 17))
                        .foregroundStyle(focused ? Color.appSecondary : Color.appTextSecondary)
                        .frame(width: 22)
                }
                content
                    .font(.system(size: 17))
                    .foregroundStyle(Color.appTextPrimary)
                    .tint(Color.appSecondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 15)
            .background(Color.appTextFieldBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(focused ? Color.appSecondary : Color.appTextPrimary.opacity(0.06),
                            lineWidth: focused ? 1.5 : 1)
            )
            .animation(.easeOut(duration: 0.15), value: focused)
        }
    }
}

struct AuthMessage: View {
    let text: String

    var body: some View {
        if !text.isEmpty {
            Label(text, systemImage: "exclamationmark.circle.fill")
                .appFont(.subheadline)
                .foregroundStyle(Color.appError)
                .frame(maxWidth: .infinity, alignment: .leading)
                .transition(.opacity)
        }
    }
}

struct AuthPrimaryButton: View {
    let title: String
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if isLoading {
                    ProgressView().tint(.white)
                } else {
                    Text(title).appFont(.headline)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Color.appSecondary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .foregroundStyle(.white)
            .shadow(color: Color.appSecondary.opacity(0.35), radius: 16, y: 8)
        }
        .buttonStyle(PressableScale())
        .disabled(isLoading)
        .opacity(isLoading ? 0.9 : 1)
    }
}

struct PressableScale: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
