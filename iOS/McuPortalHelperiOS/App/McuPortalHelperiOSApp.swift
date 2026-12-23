import SwiftUI

@main
struct McuPortalHelperiOSApp: App {
    @StateObject private var model = AppModel()
    @State private var themeManager = ThemeManager.shared
    @State private var showLaunchSplash = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                MainTabView()
                    .environmentObject(model)
                    .environment(themeManager)
                    .preferredColorScheme(themeManager.appearanceMode.colorScheme)

                if showLaunchSplash || themeManager.isShowingReplaySplash {
                    LaunchSplashView {
                        withAnimation(.easeOut(duration: 0.32)) {
                            showLaunchSplash = false
                            themeManager.isShowingReplaySplash = false
                        }
                    }
                    .environment(themeManager)
                    .transition(.opacity)
                    .zIndex(10)
                }
            }
            .alert(item: $model.webAlert) { alert in
                Alert(
                    title: Text(alert.title),
                    message: Text(alert.message),
                    dismissButton: .default(Text("確定"))
                )
            }
        }
    }
}
