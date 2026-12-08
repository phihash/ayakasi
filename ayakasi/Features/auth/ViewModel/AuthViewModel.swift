import Foundation
import SwiftUI
import FirebaseAuth
import os

enum AuthStatus {
    case none              // 何もしてない
    case waitingVerification  // 新規登録済みだがメール認証待ち
    case authenticated     // 認証済み（ログイン済み）
}



@MainActor
class AuthViewModel : ObservableObject{
    
    @Published private(set) var authStatus: AuthStatus = .none
    @Published var email = ""
    @Published var password = ""
    @Published var confirmPassword = ""
    @Published var deleteErrorMessage: String?
    @Published var isProcessing = false

    private let authService = AuthService.shared
    private var authStateHandle: AuthStateDidChangeListenerHandle?

    init(){
        setupAuthStateListener()
    }

    deinit {
        if let authStateHandle {
            authService.removeAuthStateListener(authStateHandle)
        }
    }
    
    private func setupAuthStateListener(){
        authStateHandle = authService.observeAuthState { [weak self] in
            self?.applyAuthState()
        }
    }

    private func applyAuthState() {
        guard let user = authService.currentUser else {
            authStatus = .none
            return
        }
        authStatus = user.isEmailVerified ? .authenticated : .waitingVerification
    }
    
    func signUp() async -> String? {
        guard !email.isEmpty && !password.isEmpty && !confirmPassword.isEmpty else {
            return "全ての項目を入力してください"
        }
        guard password == confirmPassword else {
            return "パスワードが一致しません"
        }
        guard password.count >= 6 else {
            return "パスワードは6文字以上で入力してください"
        }

        guard !isProcessing else { return nil }
        isProcessing = true
        defer { isProcessing = false }

        do {
            try await authService.signUpWithEmailVerification(email: email, password: password)
            applyAuthState()
            clearFields()
            return nil
        } catch {
            Logger.auth.error("登録エラー: \(String(describing: error))")
            switch (error as NSError).code {
            case 17007: return "このメールアドレスは既に登録されています"
            case 17008: return "メールアドレスの形式が正しくありません"
            case 17026: return "パスワードが弱すぎます"
            case 17020: return "通信できませんでした。接続を確認してもう一度お試しください。"
            default: return "登録エラーが発生しました"
            }
        }
    }

    func clearFields(){
        email = ""
        password = ""
        confirmPassword = ""
    }
    
    func signIn() async -> String? {
        guard !email.isEmpty && !password.isEmpty else {
            return "メールアドレスとパスワードを入力してください"
        }
        guard !isProcessing else { return "処理中です。少し待ってからもう一度お試しください。" }
        isProcessing = true
        defer { isProcessing = false }

        do {
            try await authService.signIn(email: email, password: password)
            applyAuthState()
            guard authStatus == .authenticated else {
                return "メールアドレスの認証が完了していません"
            }
            clearFields()
            return nil
        } catch {
            Logger.auth.error("ログインエラー: \(String(describing: error))")
            switch (error as NSError).code {
            case 17004, 17009, 17011: return "メールアドレスまたはパスワードが正しくありません"
            case 17008: return "メールアドレスの形式が正しくありません"
            case 17020: return "通信できませんでした。接続を確認してもう一度お試しください。"
            default: return "ログインエラーが発生しました"
            }
        }
    }

    func sendPasswordReset(to address: String) async -> String? {
        guard !isProcessing else { return "処理中です。少し待ってからもう一度お試しください。" }
        isProcessing = true
        defer { isProcessing = false }

        do {
            try await authService.resetPassword(email: address)
            return nil
        } catch {
            Logger.auth.error("パスワード再設定エラー: \(String(describing: error))")
            switch (error as NSError).code {
            case 17011:
                // 登録の有無を明かさないよう、未登録でも同じ完了画面を表示する。
                return nil
            case 17008:
                return "メールアドレスの形式が正しくありません"
            case 17020:
                return "通信できませんでした。接続を確認してもう一度お試しください。"
            default:
                return "再設定メールを送れませんでした。時間をおいてもう一度お試しください。"
            }
        }
    }

    /// パスワード変更。成功ならnil、失敗ならユーザー向けエラーメッセージを返す。
    func changePassword(current: String, new: String, confirm: String) async -> String? {
        guard !current.isEmpty, !new.isEmpty, !confirm.isEmpty else {
            return "すべての項目を入力してください"
        }
        guard new == confirm else {
            return "新しいパスワードが一致しません"
        }
        guard new.count >= 6 else {
            return "新しいパスワードは6文字以上で入力してください"
        }
        guard new != current else {
            return "現在のパスワードと異なるものを入力してください"
        }

        guard !isProcessing else { return nil }
        isProcessing = true
        defer { isProcessing = false }

        do {
            try await authService.updatePassword(currentPassword: current, newPassword: new)
            return nil
        } catch {
            Logger.auth.error("パスワード変更失敗: \(String(describing: error))")
            switch (error as NSError).code {
            case 17004, 17009, 17011: // 認証情報不正 / ユーザー不在 / パスワード違い
                return "現在のパスワードが正しくありません"
            case 17026: // ERROR_WEAK_PASSWORD
                return "新しいパスワードが弱すぎます"
            case 17020: // ERROR_NETWORK_REQUEST_FAILED
                return "通信に失敗しました。接続を確認してもう一度お試しください。"
            default:
                return "パスワードの変更に失敗しました。時間をおいて再度お試しください。"
            }
        }
    }

    func deleteAccount(password: String) async -> Bool {
        deleteErrorMessage = nil
        guard !password.isEmpty else {
            deleteErrorMessage = "パスワードを入力してください"
            return false
        }

        guard !isProcessing else { return false }
        isProcessing = true
        defer { isProcessing = false }

        do {
            try await authService.deleteUser(password: password)
            applyAuthState()
            clearFields()
            return true
        } catch {
            Logger.auth.error("アカウント削除失敗: \(String(describing: error))")
            switch (error as NSError).code {
            case 17004, 17009, 17011: // 認証情報不正 / ユーザー不在 / パスワード違い
                deleteErrorMessage = "パスワードが正しくありません"
            case 17020: // ERROR_NETWORK_REQUEST_FAILED
                deleteErrorMessage = "通信に失敗しました。接続を確認してもう一度お試しください。"
            default:
                deleteErrorMessage = "アカウントの削除に失敗しました。時間をおいて再度お試しください。"
            }
            return false
        }
    }

    
    func signOut() -> Bool {
        do {
            try authService.signOut()
            applyAuthState()
            clearFields()
            return true
        } catch {
            Logger.auth.error("ログアウトエラー: \(String(describing: error))")
            return false
        }
    }
    
    // メール認証状態を再チェック
    func checkEmailVerification() async -> String? {
        guard authStatus == .waitingVerification, !isProcessing else { return nil }
        isProcessing = true
        defer { isProcessing = false }

        do {
            try await authService.reloadUser()
            applyAuthState()
            return nil
        } catch {
            Logger.auth.error("ユーザー情報の更新エラー: \(String(describing: error))")
            return "メールの認証状態を確認できませんでした。もう一度お試しください。"
        }
    }
    
    // 認証メールの再送信
    func resendVerificationEmail() async -> String? {
        guard !isProcessing else { return nil }
        isProcessing = true
        defer { isProcessing = false }

        do {
            try await authService.sendEmailVerification()
            return nil
        } catch {
            Logger.auth.error("メール再送信エラー: \(String(describing: error))")
            return "認証メールを再送信できませんでした。時間をおいてもう一度お試しください。"
        }
    }
}
