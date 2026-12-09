import SwiftUI
import UIKit

@MainActor
final class AppToast: ObservableObject {
    fileprivate weak var anchor: UIView?
    private var toastWindow: ToastWindow?
    private var dismissal: Task<Void, Never>?

    enum Position { case top, bottom }
    enum Style { case standard, error }

    func show(_ message: String, position: Position = .bottom, style: Style = .standard) {
        guard let anchor, let scene = anchor.window?.windowScene else { return }
        dismissal?.cancel()

        // シートより手前に表示しつつ、キーボードは元の画面に残す。
        let window = toastWindow ?? ToastWindow(windowScene: scene)
        window.windowLevel = .normal + 1
        window.backgroundColor = .clear
        window.overrideUserInterfaceStyle = anchor.traitCollection.userInterfaceStyle
        let controller = UIHostingController(rootView: ToastBanner(
            message: message, position: position, style: style,
            dismiss: { [weak self] in self?.dismiss() },
            updateCloseButtonFrame: { [weak window] in window?.closeButtonFrame = $0 }
        ))
        let banner = controller.view!
        banner.backgroundColor = .clear
        window.rootViewController = controller
        toastWindow = window
        window.isHidden = false

        banner.alpha = 0
        banner.transform = UIAccessibility.isReduceMotionEnabled ? .identity : CGAffineTransform(translationX: 0, y: position == .top ? -16 : 16)
        UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
            banner.alpha = 1
            banner.transform = .identity
        }

        UIAccessibility.post(notification: .announcement, argument: message)
        dismissal = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            self?.dismiss()
        }
    }

    private func dismiss() {
        dismissal?.cancel()
        dismissal = nil
        guard let controller = toastWindow?.rootViewController else { return }
        UIView.animate(withDuration: 0.18, delay: 0, options: [.beginFromCurrentState]) {
            controller.view.alpha = 0
        } completion: { [weak self] _ in
            guard self?.toastWindow?.rootViewController === controller else { return }
            self?.toastWindow?.isHidden = true
            self?.toastWindow = nil
        }
    }
}

private final class ToastWindow: UIWindow {
    var closeButtonFrame: CGRect = .zero

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        guard let banner = rootViewController?.view else { return false }
        return closeButtonFrame.contains(banner.convert(point, from: self))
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
    let dismiss: () -> Void
    let updateCloseButtonFrame: (CGRect) -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var bottomInset: CGFloat { verticalSizeClass == .compact ? 48 : 68 }

    private var textColor: Color {
        guard style == .error else { return .appBackground }
        return colorScheme == .dark ? .black : .white
    }

    var body: some View {
        HStack(spacing: 8) {
            Text(message)
                .appFont(.subheadline, weight: .medium)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 12)

            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("通知を閉じる")
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { updateCloseButtonFrame($0) }
        }
        .foregroundStyle(textColor)
        .padding(.leading, 16)
        .padding(.trailing, 4)
        .frame(maxWidth: 568, minHeight: 48, alignment: .leading)
        .background(style == .error ? Color.appError : Color.appTextPrimary, in: RoundedRectangle(cornerRadius: 6))
        .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
        .padding(.horizontal, 16)
        .padding(.top, position == .top ? 8 : 0)
        .padding(.bottom, position == .bottom ? bottomInset : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: position == .top ? .top : .bottom)
    }
}
