import ImageIO
import SwiftUI
import UIKit

extension Notification.Name {
    static let appIconDidChange = Notification.Name("appIconDidChange")
}

enum AppIcon: String, CaseIterable, Identifiable {
    case primary
    case kappa = "KappaIcon"
    case rokuro = "RokuroIcon"

    var id: String { rawValue }

    var alternateIconName: String? {
        self == .primary ? nil : rawValue
    }

    var title: String {
        switch self {
        case .primary:
            return "小僧アイコン"
        case .kappa:
            return "河童アイコン"
        case .rokuro:
            return "ろくろ首アイコン"
        }
    }

    var imageName: String {
        switch self {
        case .primary:
            return "settingIcon"
        case .kappa:
            return "kappaicon1"
        case .rokuro:
            return "rokuroicon"
        }
    }
}

struct IconSelect: View {
    @State private var selectedIconName = UIApplication.shared.alternateIconName
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isChanging = false
    @State private var sawSystemAlert = false
    @State private var pendingReaction: AppIcon?
    @State private var playCount: [AppIcon: Int] = [:]
    @State private var errorToast: (id: UUID, message: String)?

    var body: some View {
        List {
            Section {
                ForEach(AppIcon.allCases) { icon in
                    Button {
                        changeIcon(to: icon)
                    } label: {
                        HStack(spacing: 14) {
                            thumbnail(for: icon)
                                .frame(width: 54, height: 54)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .accessibilityHidden(true)

                            Text(icon.title)
                                .appFont(.subheadline)
                                .foregroundStyle(.primary)

                            Spacer()

                            if selectedIconName == icon.alternateIconName {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(Color.appSecondary)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(isChanging || selectedIconName == icon.alternateIconName)
                }
            }
        }
        .navigationTitle("アプリアイコン")
        .navigationBarTitleDisplayMode(.inline)
        .overlay(alignment: .bottom) {
            if let errorToast {
                Text(errorToast.message)
                    .appFont(.subheadline)
                    .foregroundStyle(Color.appTextPrimary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                    .padding()
                    .allowsHitTesting(false)
                    .task(id: errorToast.id) {
                        UIAccessibility.post(notification: .announcement, argument: errorToast.message)
                        try? await Task.sleep(for: .seconds(5))
                        guard !Task.isCancelled else { return }
                        self.errorToast = nil
                    }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active && (isChanging || pendingReaction != nil) {
                sawSystemAlert = true
            }
        }
        .task(id: scenePhase == .active && !reduceMotion ? pendingReaction : nil) {
            guard let icon = pendingReaction, scenePhase == .active, !reduceMotion else { return }
            // iOSのアイコン変更通知が閉じて、行が見えてから再生する。
            do {
                try await Task.sleep(for: sawSystemAlert ? .milliseconds(300) : .seconds(2))
                playCount[icon, default: 0] += 1
                pendingReaction = nil
            } catch { }
        }
        .onDisappear {
            pendingReaction = nil
            errorToast = nil
        }
        .onAppear {
            selectedIconName = UIApplication.shared.alternateIconName
        }
    }

    private func changeIcon(to icon: AppIcon) {
        guard UIApplication.shared.supportsAlternateIcons else {
            errorToast = (UUID(), "この端末ではアプリアイコンの変更に対応していません。")
            return
        }

        guard !isChanging, selectedIconName != icon.alternateIconName else { return }
        errorToast = nil
        pendingReaction = nil
        sawSystemAlert = false
        isChanging = true
        UIApplication.shared.setAlternateIconName(icon.alternateIconName) { error in
            DispatchQueue.main.async {
                isChanging = false
                if let error {
                    errorToast = (UUID(), "アイコンを変更できませんでした。\n" + error.localizedDescription)
                    return
                }

                selectedIconName = icon.alternateIconName
                pendingReaction = reduceMotion ? nil : icon
                NotificationCenter.default.post(name: .appIconDidChange, object: nil)
            }
        }
    }

    @ViewBuilder
    private func thumbnail(for icon: AppIcon) -> some View {
        if reduceMotion || selectedIconName != icon.alternateIconName {
            Image(icon.imageName).resizable().scaledToFill()
        } else {
            AppIconReaction(icon: icon, playCount: playCount[icon, default: 0])
        }
    }
}

struct AppIconReaction: View {
    let icon: AppIcon
    let playCount: Int

    var body: some View {
        let image = Image(icon.imageName).resizable().scaledToFill()
        image.keyframeAnimator(initialValue: 0.0, trigger: playCount) { content, time in
            if time <= 0 || time >= 1 {
                content
            } else {
                switch icon {
                case .primary:
                    if let frame = Self.blinkFrame(at: time) {
                        Image(decorative: frame, scale: 1).resizable().scaledToFit()
                    } else {
                        content
                    }
                case .kappa:
                    content.overlay { Self.waterSplash(at: time) }
                case .rokuro:
                    Self.stretchNeck(image: Image(icon.imageName), at: time)
                }
            }
        } keyframes: { _ in
            MoveKeyframe(0)
            LinearKeyframe(1, duration: 0.85)
            MoveKeyframe(0)
        }
    }

    nonisolated private static let blinkFrames: [CGImage] = {
        guard let url = Bundle.main.url(forResource: "kozou-blink", withExtension: "gif"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return [] }
        return (0..<CGImageSourceGetCount(source)).compactMap { CGImageSourceCreateImageAtIndex(source, $0, nil) }
    }()

    nonisolated private static func blinkFrame(at time: Double) -> CGImage? {
        guard !blinkFrames.isEmpty else { return nil }
        // 設定ヘッダー用GIFの長い待機を省いて、一度だけまばたきさせる。
        let progress = min(max((time - 0.18) / 0.48, 0), 1)
        let index = Int(progress * Double(blinkFrames.count))
        return index < blinkFrames.count ? blinkFrames[index] : blinkFrames[0]
    }

    nonisolated private static func waterSplash(at time: Double) -> some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 54, y: size.height / 54)
            let dish = CGRect(x: 17, y: 10.7, width: 20, height: 6.3)
            let water = Color(red: 0.36, green: 0.67, blue: 0.73)
            let lift = sin(.pi * time)
            var surface = context
            surface.clip(to: Path(ellipseIn: dish))
            var wave = Path()
            wave.move(to: CGPoint(x: 16, y: 14))
            wave.addCurve(to: CGPoint(x: 38, y: 14),
                          control1: CGPoint(x: 23, y: 14 - 7 * sin(2 * .pi * time)),
                          control2: CGPoint(x: 31, y: 14 + 7 * sin(2 * .pi * time)))
            wave.addLine(to: CGPoint(x: 38, y: 18))
            wave.addLine(to: CGPoint(x: 16, y: 18))
            wave.closeSubpath()
            surface.fill(wave, with: .color(water.opacity(0.8 * lift)))
            context.opacity = lift
            context.fill(Path(ellipseIn: CGRect(x: 31 + 3 * time, y: 12 - 8 * lift, width: 2.6, height: 3.4)), with: .color(water))
            context.fill(Path(ellipseIn: CGRect(x: 20 - 2 * time, y: 12 - 5 * lift, width: 1.8, height: 2.4)), with: .color(water))
        }
    }

    nonisolated private static func stretchNeck(image: Image, at time: Double) -> some View {
        Canvas { context, size in
            // 元絵の頭と襟は等倍のまま、間の首の帯だけを縦に伸ばす。
            let side = size.height
            let headEnd = side * 0.515
            let collar = side * 0.67
            let lift = side * 0.076 * pow(sin(.pi * time), 2)
            let bounds = CGRect(origin: .zero, size: size)
            context.draw(image, in: bounds)

            var head = context
            head.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: headEnd - lift)))
            head.draw(image, in: bounds.offsetBy(dx: 0, dy: -lift))

            let stretch = (collar - headEnd + lift) / (collar - headEnd)
            var neck = context
            neck.clip(to: Path(CGRect(x: 0, y: headEnd - lift, width: size.width, height: collar - headEnd + lift)))
            neck.draw(image, in: CGRect(x: 0, y: collar * (1 - stretch), width: size.width, height: side * stretch))
        }
    }
}
