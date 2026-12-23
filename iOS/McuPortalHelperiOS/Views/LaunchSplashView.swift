import SwiftUI
import UIKit

struct LaunchSplashView: View {
    @Environment(ThemeManager.self) private var themeManager
    var onFinished: (() -> Void)? = nil

    @State private var stage: Int = 0

    private let logoSize: CGFloat = 128
    private let cornerRadius: CGFloat = 28

    var body: some View {
        ZStack {
            Color(.systemBackground)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                Spacer()

                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [themeManager.primaryColor, themeManager.primaryColor.opacity(0.72)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: logoSize, height: logoSize)
                        .shadow(color: themeManager.primaryColor.opacity(0.32), radius: 20, y: 10)
                        .scaleEffect(stage >= 1 ? 1 : 0.78)
                        .opacity(stage >= 1 ? 1 : 0)

                    Image("LaunchLogo")
                        .resizable()
                        .scaledToFill()
                        .frame(width: logoSize, height: logoSize)
                        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                        .scaleEffect(stage >= 2 ? 1 : 0.88)
                        .opacity(stage >= 2 ? 1 : 0)
                }

                VStack(spacing: 6) {
                    Text("銘傳校務助手")
                        .font(.title2.bold())
                        .foregroundStyle(.primary)

                    Text("McuPortalHelper")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .tracking(1.2)
                }
                .opacity(stage >= 2 ? 1 : 0)
                .offset(y: stage >= 2 ? 0 : 8)

                Spacer()

                AppVersionBadgeView(badgeTint: themeManager.primaryColor)
                    .padding(.bottom, 28)
            }
        }
        .task {
            await runSequence()
        }
    }

    @MainActor
    private func runSequence() async {
        stage = 0
        try? await Task.sleep(for: .milliseconds(90))
        withAnimation(.spring(response: 0.42, dampingFraction: 0.80)) {
            stage = 1
        }
        try? await Task.sleep(for: .milliseconds(220))
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
            stage = 2
        }
        try? await Task.sleep(for: .milliseconds(580))
        onFinished?()
    }
}

struct AppVersionBadgeView: View {
    var badgeTint: Color = Color(hex: "#157F63")

    private var versionString: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "v\(short) [build\(build)]"
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(versionString)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
            Text("iOS")
                .font(.caption2.weight(.bold))
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(badgeTint.opacity(0.15), in: Capsule())
                .foregroundStyle(badgeTint)
        }
    }
}
