import SwiftUI
import UIKit

@MainActor
final class AppToast: ObservableObject {
    fileprivate weak var anchor: UIView?
    private var toastWindow: UIWindow?
    private var dismissal: Task<Void, Never>?

    enum Position { case top, bottom }
    enum Style { case standard, error }

    func show(_ message: String, position: Position = .bottom, style: Style = .standard) {
        guard let anchor, let scene = anchor.window?.windowScene else { return }
        dismissal?.cancel()

        // シートより手前に表示しつつ、キーボードとタップは元の画面に渡す。
        let window = toastWindow ?? UIWindow(windowScene: scene)
        window.windowLevel = .normal + 1
        window.backgroundColor = .clear
        window.isUserInteractionEnabled = false
        window.overrideUserInterfaceStyle = anchor.traitCollection.userInterfaceStyle
        let controller = UIHostingController(rootView: ToastBanner(message: message, position: position, style: style))
        let banner = controller.view!
        banner.backgroundColor = .clear
        window.rootViewController = controller
        toastWindow = window
        window.isHidden = false

        banner.alpha = 0
        banner.transform = UIAccessibility.isReduceMotionEnabled ? .identity : CGAffineTransform(translationX: 0, y: position == .top ? -16 : 16)
        UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut]) {
            banner.alpha = 1
            banner.transform = .identity
        }

        UIAccessibility.post(notification: .announcement, argument: message)
        dismissal = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            UIView.animate(withDuration: 0.18) {
                banner.alpha = 0
            } completion: { _ in
                guard self?.toastWindow?.rootViewController === controller else { return }
                self?.toastWindow?.isHidden = true
                self?.toastWindow = nil
            }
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
    let position: AppToast.Position
    let style: AppToast.Style
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var bottomInset: CGFloat { verticalSizeClass == .compact ? 48 : 68 }

    private var textColor: Color {
        guard style == .error else { return .appBackground }
        return colorScheme == .dark ? .black : .white
    }

    var body: some View {
        Text(message)
            .appFont(.subheadline, weight: .medium)
            .foregroundStyle(textColor)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: 568, minHeight: 48, alignment: .leading)
            .background(style == .error ? Color.appError : Color.appTextPrimary, in: RoundedRectangle(cornerRadius: 6))
            .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
            .padding(.horizontal, 16)
            .padding(.top, position == .top ? 8 : 0)
            .padding(.bottom, position == .bottom ? bottomInset : 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: position == .top ? .top : .bottom)
    }
}
