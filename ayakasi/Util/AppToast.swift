import SwiftUI
import UIKit

@MainActor
final class AppToast: ObservableObject {
    fileprivate weak var anchor: UIView?
    private var toastWindow: UIWindow?
    private var dismissal: Task<Void, Never>?

    func show(_ message: String) {
        guard let anchor, let scene = anchor.window?.windowScene else { return }
        dismissal?.cancel()

        // シートより手前に表示しつつ、キーボードとタップは元の画面に渡す。
        let window = toastWindow ?? UIWindow(windowScene: scene)
        window.windowLevel = .normal + 1
        window.backgroundColor = .clear
        window.isUserInteractionEnabled = false
        window.overrideUserInterfaceStyle = anchor.traitCollection.userInterfaceStyle
        let controller = UIHostingController(rootView: ToastBanner(message: message))
        controller.view.backgroundColor = .clear
        window.rootViewController = controller
        toastWindow = window
        window.isHidden = false

        UIAccessibility.post(notification: .announcement, argument: message)
        dismissal = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(5)) } catch { return }
            self?.toastWindow?.isHidden = true
            self?.toastWindow = nil
        }
    }
}

struct AppToastHost: ViewModifier {
    @StateObject private var toast = AppToast()

    func body(content: Content) -> some View {
        content
            .environmentObject(toast)
            .background { ToastAnchor(toast: toast) }
    }
}

private struct ToastAnchor: UIViewRepresentable {
    let toast: AppToast

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        toast.anchor = view
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {}
}

private struct ToastBanner: View {
    let message: String

    var body: some View {
        Text(message)
            .appFont(.subheadline, weight: .medium)
            .foregroundStyle(Color.appTextPrimary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
